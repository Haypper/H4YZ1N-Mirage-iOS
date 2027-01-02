// H4 Miragem — casca Xbox One S DevMode: WebView2 fullscreen rodando o
// export Web (single-thread) do Godot, com a ponte LAN nativa (LanBridge).
// © H4YZ1N · @xzfelipezs
using System;
using System.Collections.Generic;
using System.IO;
using Windows.ApplicationModel;
using Windows.Data.Json;
using Windows.UI.Core;
using Windows.UI.ViewManagement;
using Windows.UI.Xaml;
using Windows.UI.Xaml.Controls;
using Microsoft.Web.WebView2.Core;

namespace H4MiragemXbox
{
    public sealed partial class MainPage : Page
    {
        // Injetado antes de qualquer script da pagina: window.H4Lan com fila
        // de eventos (drain) e cmd() -> postMessage pro C#.
        private const string ScriptH4Lan =
            "(function(){if(window.H4Lan)return;var fila=[];" +
            "window.H4Lan={_fila:fila," +
            "_push:function(ev){try{if(typeof ev==='string')ev=JSON.parse(ev);}catch(e){return;}fila.push(ev);}," +
            "drain:function(){var r=JSON.stringify(fila);fila.length=0;return r;}," +
            "cmd:function(s){window.chrome.webview.postMessage(typeof s==='string'?s:JSON.stringify(s));}" +
            "};})();";

        private readonly LanBridge _ponte = new LanBridge();
        private readonly List<string> _pendentes = new List<string>();
        private bool _paginaPronta;

        public MainPage()
        {
            InitializeComponent();
            ApplicationView.GetForCurrentView().TryEnterFullScreenMode();
            _ponte.Evento += OnEventoPonte;
            Loaded += OnLoaded;
        }

        private async void OnLoaded(object sender, RoutedEventArgs e)
        {
            Loaded -= OnLoaded;
            try
            {
                await Jogo.EnsureCoreWebView2Async();
                CoreWebView2 core = Jogo.CoreWebView2;
                core.Settings.IsWebMessageEnabled = true;
                core.Settings.IsScriptEnabled = true;
                core.Settings.AreDevToolsEnabled = false;
                core.Settings.IsStatusBarEnabled = false;
                core.WebMessageReceived += OnWebMessage;
                core.ProcessFailed += OnProcessFailed;
                core.NavigationCompleted += OnNavigationCompleted;
                await core.AddScriptToExecuteOnDocumentCreatedAsync(ScriptH4Lan);

                // Arquivos do jogo (export Web do Godot) vao na pasta jogo\ do pacote.
                string pasta = Path.Combine(Package.Current.InstalledLocation.Path, "jogo");
                core.SetVirtualHostNameToFolderMapping(
                    "h4miragem.local", pasta, CoreWebView2HostResourceAccessKind.Allow);
                Jogo.Source = new Uri("https://h4miragem.local/index.html");
                Jogo.Focus(FocusState.Programmatic); // gamepad/teclado direto na pagina
            }
            catch (Exception ex)
            {
                MostrarErro("H4 Miragem nao conseguiu abrir o WebView2.\n\n" + ex);
            }
        }

        private void OnWebMessage(CoreWebView2 sender, CoreWebView2WebMessageReceivedEventArgs args)
        {
            string msg;
            try { msg = args.TryGetWebMessageAsString(); }
            catch { msg = args.WebMessageAsJson; }
            _ponte.HandleCommand(msg);
        }

        private void OnNavigationCompleted(CoreWebView2 sender, CoreWebView2NavigationCompletedEventArgs args)
        {
            if (!args.IsSuccess)
            {
                MostrarErro("H4 Miragem nao carregou o jogo (jogo/index.html).\nErro de navegacao: " + args.WebErrorStatus);
                return;
            }
            _paginaPronta = true;
            List<string> fila;
            lock (_pendentes)
            {
                fila = new List<string>(_pendentes);
                _pendentes.Clear();
            }
            foreach (string json in fila) Empurrar(json);
            _ponte.EmitirIps(); // jogo ja sabe o IP do Xbox sem pedir
            Jogo.Focus(FocusState.Programmatic);
        }

        private void OnProcessFailed(CoreWebView2 sender, CoreWebView2ProcessFailedEventArgs args)
        {
            MostrarErro("O WebView2 do H4 Miragem caiu (" + args.ProcessFailedKind + ").\nFecha e abre o jogo de novo.");
        }

        // Evento da ponte (pode vir de thread de socket) -> H4Lan._push na pagina.
        private void OnEventoPonte(string json)
        {
            var _ = Dispatcher.RunAsync(CoreDispatcherPriority.Normal, () =>
            {
                if (!_paginaPronta)
                {
                    lock (_pendentes) { _pendentes.Add(json); }
                    return;
                }
                Empurrar(json);
            });
        }

        private async void Empurrar(string json)
        {
            try
            {
                if (Jogo.CoreWebView2 == null) return;
                // JSON escapado como string literal: _push faz JSON.parse.
                string literal = JsonValue.CreateStringValue(json).Stringify();
                await Jogo.CoreWebView2.ExecuteScriptAsync(
                    "window.H4Lan&&H4Lan._push(" + literal + ")");
            }
            catch
            {
                // Pagina trocando/fechando: evento perdido, jogo pede de novo se precisar.
            }
        }

        private void MostrarErro(string texto)
        {
            Jogo.Visibility = Visibility.Collapsed;
            Erro.Text = texto;
            Erro.Visibility = Visibility.Visible;
        }
    }
}
