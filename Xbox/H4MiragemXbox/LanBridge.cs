// H4 Miragem — ponte LAN nativa (UWP) pro jogo Godot rodando no WebView2.
// © H4YZ1N · @xzfelipezs
//
// O export Web do Godot nao tem socket raw, entao quem faz rede e o C#:
//   TCP 24567 (jogo, JSON por linha) + UDP 24568 (descoberta/beacon).
// A pagina fala com a gente via window.H4Lan (script injetado na MainPage):
//   JS -> nativo: H4Lan.cmd(jsonString) -> postMessage -> HandleCommand()
//   nativo -> JS: evento Evento(jsonString) -> H4Lan._push(...) -> fila
//                 que o jogo drena com H4Lan.drain().
using System;
using System.Collections.Generic;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Windows.Data.Json;
using Windows.Networking;
using Windows.Networking.Connectivity;
using Windows.Networking.Sockets;
using Windows.Storage.Streams;

namespace H4MiragemXbox
{
    public sealed class LanBridge : IDisposable
    {
        public const string PortaJogo = "24567";
        public const string PortaDescoberta = "24568";
        private const int MaxLinhaBytes = 1024 * 1024;

        /// Evento JSON (string) pra empurrar pra pagina via H4Lan._push.
        public event Action<string> Evento;

        private sealed class Conexao
        {
            public int Id;
            public StreamSocket Socket;
            public readonly SemaphoreSlim TravaEscrita = new SemaphoreSlim(1, 1);
        }

        private readonly object _trava = new object();
        private readonly Dictionary<int, Conexao> _conexoes = new Dictionary<int, Conexao>();
        private StreamSocketListener _listener;
        private DatagramSocket _descoberta;   // escuta beacons (discover)
        private DatagramSocket _anuncio;      // manda beacons (announce)
        private int _proxId = 1;              // ids de quem entra no anfitriao; 0 = anfitriao (lado cliente)

        // ---------- entrada: comandos vindos do JS ----------

        public void HandleCommand(string json)
        {
            JsonObject cmd;
            if (string.IsNullOrEmpty(json) || !JsonObject.TryParse(json, out cmd))
            {
                EmitErro("comando invalido");
                return;
            }
            string nome = LerString(cmd, "cmd");
            // Fire-and-forget com try/catch dentro: erro vira evento "erro", nunca derruba o app.
            var _ = ExecutarAsync(nome, cmd);
        }

        private async Task ExecutarAsync(string nome, JsonObject cmd)
        {
            try
            {
                switch (nome)
                {
                    case "listen":
                        await ListenAsync();
                        break;
                    case "connect":
                        await ConnectAsync(LerString(cmd, "ip"));
                        break;
                    case "send":
                        await SendAsync(LerInt(cmd, "id", -1), LerString(cmd, "linha"));
                        break;
                    case "close":
                        CloseTcp();
                        break;
                    case "announce":
                        await AnnounceAsync(LerString(cmd, "json"));
                        break;
                    case "discover":
                        await DiscoverAsync(LerBool(cmd, "ligar"));
                        break;
                    case "ips":
                        EmitirIps();
                        break;
                    default:
                        EmitErro("comando desconhecido: " + nome);
                        break;
                }
            }
            catch (Exception ex)
            {
                EmitErro(nome + ": " + ex.Message);
            }
        }

        // ---------- TCP: anfitriao ----------

        private async Task ListenAsync()
        {
            lock (_trava)
            {
                if (_listener != null) return; // ja escutando
            }
            var listener = new StreamSocketListener();
            listener.ConnectionReceived += OnConnectionReceived;
            try
            {
                await listener.BindServiceNameAsync(PortaJogo);
            }
            catch
            {
                listener.Dispose();
                throw;
            }
            lock (_trava)
            {
                if (_listener != null) { listener.Dispose(); return; }
                _listener = listener;
            }
        }

        private void OnConnectionReceived(StreamSocketListener sender, StreamSocketListenerConnectionReceivedEventArgs args)
        {
            var conn = new Conexao { Socket = args.Socket };
            lock (_trava)
            {
                conn.Id = _proxId++;
                _conexoes[conn.Id] = conn;
            }
            var ev = new JsonObject();
            ev["ev"] = JsonValue.CreateStringValue("conn");
            ev["id"] = JsonValue.CreateNumberValue(conn.Id);
            Emit(ev);
            var _ = LerLoopAsync(conn);
        }

        // ---------- TCP: cliente (entra no anfitriao, id 0) ----------

        private async Task ConnectAsync(string ip)
        {
            if (string.IsNullOrWhiteSpace(ip))
            {
                EmitErro("connect sem ip");
                return;
            }
            FecharConexao(0); // troca de anfitriao: derruba a anterior sem emitir closed
            var socket = new StreamSocket();
            try
            {
                await socket.ConnectAsync(new HostName(ip.Trim()), PortaJogo);
            }
            catch
            {
                socket.Dispose();
                throw;
            }
            var conn = new Conexao { Id = 0, Socket = socket };
            lock (_trava) { _conexoes[0] = conn; }
            var ev = new JsonObject();
            ev["ev"] = JsonValue.CreateStringValue("conectado");
            Emit(ev);
            var _ = LerLoopAsync(conn);
        }

        // ---------- leitura: linhas UTF-8 separadas por \n ----------

        private async Task LerLoopAsync(Conexao conn)
        {
            var pendente = new List<byte>();
            DataReader reader = null;
            try
            {
                reader = new DataReader(conn.Socket.InputStream);
                reader.InputStreamOptions = InputStreamOptions.Partial;
                while (true)
                {
                    uint lidos = await reader.LoadAsync(8192);
                    if (lidos == 0) break; // outro lado fechou
                    var bytes = new byte[reader.UnconsumedBufferLength];
                    reader.ReadBytes(bytes);
                    pendente.AddRange(bytes);

                    int corte;
                    while ((corte = pendente.IndexOf((byte)'\n')) >= 0)
                    {
                        int tam = corte;
                        if (tam > 0 && pendente[tam - 1] == (byte)'\r') tam--;
                        string linha = Encoding.UTF8.GetString(pendente.GetRange(0, tam).ToArray());
                        pendente.RemoveRange(0, corte + 1);
                        if (linha.Length == 0) continue;
                        var ev = new JsonObject();
                        ev["ev"] = JsonValue.CreateStringValue("data");
                        ev["id"] = JsonValue.CreateNumberValue(conn.Id);
                        ev["linha"] = JsonValue.CreateStringValue(linha);
                        Emit(ev);
                    }
                    if (pendente.Count > MaxLinhaBytes)
                    {
                        EmitErro("linha grande demais, conexao " + conn.Id + " fechada");
                        break;
                    }
                }
            }
            catch
            {
                // Queda de rede / socket fechado por nos: tratado abaixo como closed.
            }
            finally
            {
                if (reader != null)
                {
                    try { reader.DetachStream(); } catch { }
                    reader.Dispose();
                }
                // So emite closed se esta conexao ainda e a registrada:
                // close/connect novo ja tiraram ela do mapa e nao devem
                // gerar closed atrasado que mataria a sessao nova no jogo.
                bool eraAtual = false;
                lock (_trava)
                {
                    Conexao atual;
                    if (_conexoes.TryGetValue(conn.Id, out atual) && ReferenceEquals(atual, conn))
                    {
                        _conexoes.Remove(conn.Id);
                        eraAtual = true;
                    }
                }
                try { conn.Socket.Dispose(); } catch { }
                if (eraAtual)
                {
                    var ev = new JsonObject();
                    ev["ev"] = JsonValue.CreateStringValue("closed");
                    ev["id"] = JsonValue.CreateNumberValue(conn.Id);
                    Emit(ev);
                }
            }
        }

        // ---------- escrita ----------

        private async Task SendAsync(int id, string linha)
        {
            Conexao conn;
            lock (_trava)
            {
                if (!_conexoes.TryGetValue(id, out conn)) return; // ja caiu: ignora calado
            }
            await conn.TravaEscrita.WaitAsync();
            try
            {
                var writer = new DataWriter(conn.Socket.OutputStream);
                writer.UnicodeEncoding = Windows.Storage.Streams.UnicodeEncoding.Utf8;
                writer.WriteString((linha ?? "") + "\n");
                await writer.StoreAsync();
                writer.DetachStream();
                writer.Dispose();
            }
            catch (Exception ex)
            {
                EmitErro("send " + id + ": " + ex.Message);
                try { conn.Socket.Dispose(); } catch { } // loop de leitura emite closed
            }
            finally
            {
                conn.TravaEscrita.Release();
            }
        }

        // ---------- UDP: anuncio (beacon) ----------

        private async Task AnnounceAsync(string json)
        {
            if (string.IsNullOrEmpty(json)) return;
            lock (_trava)
            {
                if (_anuncio == null) _anuncio = new DatagramSocket();
            }
            DatagramSocket socket;
            lock (_trava) { socket = _anuncio; }

            var alvos = new List<string> { "255.255.255.255" };
            foreach (string ip in ListarIps())
            {
                string[] partes = ip.Split('.');
                if (partes.Length == 4)
                {
                    string broadcast = partes[0] + "." + partes[1] + "." + partes[2] + ".255";
                    if (!alvos.Contains(broadcast)) alvos.Add(broadcast);
                }
            }

            int enviados = 0;
            Exception ultimoErro = null;
            foreach (string alvo in alvos)
            {
                try
                {
                    using (var stream = await socket.GetOutputStreamAsync(new HostName(alvo), PortaDescoberta))
                    {
                        var writer = new DataWriter(stream);
                        writer.UnicodeEncoding = Windows.Storage.Streams.UnicodeEncoding.Utf8;
                        writer.WriteString(json);
                        await writer.StoreAsync();
                        writer.DetachStream();
                        writer.Dispose();
                    }
                    enviados++;
                }
                catch (Exception ex)
                {
                    ultimoErro = ex; // broadcast global pode falhar; o da sub-rede costuma passar
                }
            }
            if (enviados == 0 && ultimoErro != null)
                EmitErro("announce: " + ultimoErro.Message);
        }

        // ---------- UDP: descoberta ----------

        private async Task DiscoverAsync(bool ligar)
        {
            if (!ligar)
            {
                DatagramSocket velho;
                lock (_trava) { velho = _descoberta; _descoberta = null; }
                if (velho != null) velho.Dispose();
                return;
            }
            lock (_trava)
            {
                if (_descoberta != null) return; // ja ligado
            }
            var socket = new DatagramSocket();
            socket.MessageReceived += OnBeacon;
            try
            {
                await socket.BindServiceNameAsync(PortaDescoberta);
            }
            catch
            {
                socket.Dispose();
                throw;
            }
            lock (_trava)
            {
                if (_descoberta != null) { socket.Dispose(); return; }
                _descoberta = socket;
            }
        }

        private void OnBeacon(DatagramSocket sender, DatagramSocketMessageReceivedEventArgs args)
        {
            try
            {
                var reader = args.GetDataReader();
                reader.UnicodeEncoding = Windows.Storage.Streams.UnicodeEncoding.Utf8;
                string json = reader.ReadString(reader.UnconsumedBufferLength);
                var ev = new JsonObject();
                ev["ev"] = JsonValue.CreateStringValue("beacon");
                ev["ip"] = JsonValue.CreateStringValue(
                    args.RemoteAddress != null ? args.RemoteAddress.CanonicalName : "");
                ev["json"] = JsonValue.CreateStringValue(json);
                Emit(ev);
            }
            catch
            {
                // Pacote estranho na porta: ignora.
            }
        }

        // ---------- IPs locais ----------

        public static List<string> ListarIps()
        {
            var lista = new List<string>();
            foreach (HostName host in NetworkInformation.GetHostNames())
            {
                if (host.Type != HostNameType.Ipv4) continue;
                string ip = host.CanonicalName;
                if (string.IsNullOrEmpty(ip) || ip == "127.0.0.1") continue;
                if (!lista.Contains(ip)) lista.Add(ip);
            }
            return lista;
        }

        public void EmitirIps()
        {
            var arr = new JsonArray();
            foreach (string ip in ListarIps())
                arr.Add(JsonValue.CreateStringValue(ip));
            var ev = new JsonObject();
            ev["ev"] = JsonValue.CreateStringValue("ips");
            ev["lista"] = arr;
            Emit(ev);
        }

        // ---------- fechamento ----------

        /// Fecha o jogo TCP (listener + conexoes). Discovery e separado:
        /// so desliga com {"cmd":"discover","ligar":false}.
        public void CloseTcp()
        {
            StreamSocketListener listener;
            List<Conexao> conns;
            lock (_trava)
            {
                listener = _listener;
                _listener = null;
                conns = new List<Conexao>(_conexoes.Values);
                _conexoes.Clear(); // loops de leitura nao emitem closed (fechamento pedido)
            }
            if (listener != null) listener.Dispose();
            foreach (Conexao conn in conns)
            {
                try { conn.Socket.Dispose(); } catch { }
            }
        }

        private void FecharConexao(int id)
        {
            Conexao conn;
            lock (_trava)
            {
                if (!_conexoes.TryGetValue(id, out conn)) return;
                _conexoes.Remove(id);
            }
            try { conn.Socket.Dispose(); } catch { }
        }

        public void Dispose()
        {
            CloseTcp();
            DatagramSocket descoberta, anuncio;
            lock (_trava)
            {
                descoberta = _descoberta; _descoberta = null;
                anuncio = _anuncio; _anuncio = null;
            }
            if (descoberta != null) descoberta.Dispose();
            if (anuncio != null) anuncio.Dispose();
        }

        // ---------- helpers ----------

        private void Emit(JsonObject ev)
        {
            var handler = Evento;
            if (handler != null) handler(ev.Stringify());
        }

        private void EmitErro(string msg)
        {
            var ev = new JsonObject();
            ev["ev"] = JsonValue.CreateStringValue("erro");
            ev["msg"] = JsonValue.CreateStringValue(msg ?? "");
            Emit(ev);
        }

        private static string LerString(JsonObject obj, string chave)
        {
            IJsonValue valor;
            if (obj.TryGetValue(chave, out valor) && valor.ValueType == JsonValueType.String)
                return valor.GetString();
            return "";
        }

        private static int LerInt(JsonObject obj, string chave, int padrao)
        {
            IJsonValue valor;
            if (obj.TryGetValue(chave, out valor) && valor.ValueType == JsonValueType.Number)
                return (int)valor.GetNumber();
            return padrao;
        }

        private static bool LerBool(JsonObject obj, string chave)
        {
            IJsonValue valor;
            if (obj.TryGetValue(chave, out valor) &&
                (valor.ValueType == JsonValueType.Boolean))
                return valor.GetBoolean();
            return false;
        }
    }
}
