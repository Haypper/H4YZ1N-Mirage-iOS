using System;
using System.Collections.Generic;
using System.IO;
using UnityEngine;
using UnityEngine.UI;

// H4 Miragem — Unity nativo (C#, sem HTML/WebView). © H4YZ1N · @xzfelipezs
// MMORPG original refeito; nao e o Mirage Realms, sem assets/codigo dele.
// Texturas PBR 8K Poly Haven CC0 em StreamingAssets/texturas-8k/<set>/
// (5 GB reais baixados por tools/download_assets.py). Runtime carrega o
// diff da regiao atual e reduz p/ 1024px na memoria; o IPA guarda os 8K.
public class H4Miragem : MonoBehaviour
{
    static readonly Vector2 World = new Vector2(260f, 190f);
    static readonly string[,] Regions = {
        {"cobblestone_square","Cidade Central"},{"medieval_blocks_06","Bairro das Casas"},
        {"castle_brick_01","Castelo"},{"forest_ground_04","Floresta Antiga"},
        {"forest_floor","Floresta Profunda"},{"mossy_cobblestone","Pantano Verde"},
        {"stone_tiles","Templo"},{"rocky_trail","Montanhas"},{"stony_dirt_path","Estradas"},
        {"dirt_floor","Vilas"},{"gravel_floor_04","Pedreira"},{"dry_ground_rocks","Deserto Dourado"},
        {"red_laterite_soil_stones","Terras Vermelhas"},{"cracked_red_ground","Vulcao da Miragem"},
        {"rock_wall_05","Caverna"},{"stone_wall","Muralhas"},{"medieval_wood","Interiores"},
        {"wood_planks_dirt","Porto da Nevoa"},{"burned_ground_01","Ruinas"},
        {"coral_ground_02","Praia"},{"coast_land_rocks_01","Costa"},{"mossy_sandstone","Masmorra"},
        {"sandstone_cracks","Deserto Profundo"},{"red_slate_roof_tiles_01","Telhados"}};
    class EnemyType { public string Nome; public Color Cor; public float Hp, Dmg; public int Xp;
        public EnemyType(string n, Color c, float h, float d, int x){Nome=n;Cor=c;Hp=h;Dmg=d;Xp=x;} }
    static readonly EnemyType[] Types = {
        new EnemyType("Slime", new Color(.35f,.9f,.4f), 40, 6, 12),
        new EnemyType("Esqueleto", new Color(.9f,.9f,.85f), 70, 10, 22),
        new EnemyType("Orc", new Color(.3f,.55f,.25f), 110, 14, 34),
        new EnemyType("Aranha", new Color(.25f,.15f,.35f), 60, 12, 26),
        new EnemyType("Lobo", new Color(.55f,.55f,.6f), 80, 13, 30),
        new EnemyType("Fantasma", new Color(.75f,.85f,1f), 90, 16, 44),
        new EnemyType("Escorpiao", new Color(.85f,.6f,.2f), 95, 15, 40),
        new EnemyType("Dragao da Miragem", new Color(.85f,.2f,.15f), 900, 30, 500)};
    class Enemy { public GameObject Node; public int Tipo; public float Hp, HpMax, Dmg, Cd, Respawn;
        public int Xp; public Vector3 Home; public bool Alive = true; }
    class Npc { public string Nome; public Vector3 Pos; }

    GameObject player, sword;
    Camera cam;
    Material groundMat;
    Dictionary<string, Texture2D> texCache = new Dictionary<string, Texture2D>();
    List<Vector3> houses = new List<Vector3>();
    List<Enemy> enemies = new List<Enemy>();
    List<Npc> npcs = new List<Npc>();
    System.Random rng = new System.Random(1337);
    Vector3 pPos = new Vector3(130, 0, 104), facing = Vector3.forward;
    float hp = 168, hpMax = 168, mp = 50, mpMax = 50;
    int level = 2, xp, gold = 628, potions = 4, kills, curRegion = -1;
    float atkCd, hurtCd; float[] skillCd = new float[3];
    Vector2 joy; int joyId = -1; Vector2 joyOrigin;
    List<string> chat = new List<string> {
        "H4: H4 Miragem Unity nativo - refeito, original.",
        "H4: Cidade Central - fale com a Ancia Luma, cace criaturas fora da praca."};
    Text lblHp, lblMp, lblTop, lblMission, lblChat, lblInv;
    RectTransform barHp, barMp;
    RawImage minimapImg; Texture2D minimapTex;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    static void Boot()
    {
        if (FindObjectOfType<H4Miragem>() == null)
            new GameObject("H4Miragem").AddComponent<H4Miragem>();
    }

    void Awake()
    {
        Screen.orientation = ScreenOrientation.LandscapeLeft;
        Application.targetFrameRate = 60;
        LoadSave();
        BuildWorld();
        BuildHud();
        ApplyRegion(0, true);
        Log("Bem-vindo a Cidade Central, H4YZ1N.");
    }

    // ---------- assets ----------
    Texture2D Tex(string slug, string mapa)
    {
        string key = slug + "/" + mapa;
        Texture2D t;
        if (texCache.TryGetValue(key, out t)) return t;
        string path = Path.Combine(Application.streamingAssetsPath,
            "texturas-8k", slug, slug + "_" + mapa + "_8k.jpg");
        if (!File.Exists(path)) return null;
        var raw = new Texture2D(2, 2, TextureFormat.RGB24, true);
        if (!raw.LoadImage(File.ReadAllBytes(path))) return null;
        // reduz p/ 1024 na memoria (o pacote guarda o 8K original)
        var rt = RenderTexture.GetTemporary(1024, 1024);
        Graphics.Blit(raw, rt);
        var prev = RenderTexture.active; RenderTexture.active = rt;
        t = new Texture2D(1024, 1024, TextureFormat.RGB24, true);
        t.ReadPixels(new Rect(0, 0, 1024, 1024), 0, 0); t.Apply(true);
        RenderTexture.active = prev; RenderTexture.ReleaseTemporary(rt);
        Destroy(raw);
        t.anisoLevel = 16; t.wrapMode = TextureWrapMode.Repeat;
        if (texCache.Count > 24) texCache.Clear();
        texCache[key] = t;
        return t;
    }
    Material Mat(string slug, Color tint, float uv)
    {
        var m = new Material(Shader.Find("Standard"));
        m.mainTexture = Tex(slug, "diff");
        m.color = tint; m.SetFloat("_Glossiness", 0.08f);
        m.mainTextureScale = new Vector2(uv, uv);
        return m;
    }
    Material Solid(Color c)
    {
        var m = new Material(Shader.Find("Standard"));
        m.color = c; m.SetFloat("_Glossiness", 0.25f); return m;
    }
    Material Glow()
    {
        var m = Solid(new Color(1f, .8f, .35f));
        m.EnableKeyword("_EMISSION");
        m.SetColor("_EmissionColor", new Color(1f, .72f, .25f) * 1.6f);
        return m;
    }
    void ApplyRegion(int idx, bool force = false)
    {
        if (idx == curRegion && !force) return;
        curRegion = idx;
        groundMat.mainTexture = Tex(Regions[idx, 0], "diff");
        groundMat.color = new Color(.92f, .9f, .86f);
        groundMat.mainTextureScale = new Vector2(110, 110);
        Log("Regiao: " + Regions[idx, 1]);
    }
    int RegionAt(Vector3 pos)
    {
        var d = new Vector2(pos.x - 130f, pos.z - 95f);
        if (d.magnitude < 26f) return 0;
        float ang = Mathf.Atan2(d.y, d.x); if (ang < 0) ang += Mathf.PI * 2f;
        return 1 + (int)(ang / (Mathf.PI * 2f) * 23f) % 23;
    }

    // ---------- mundo ----------
    GameObject Box(Transform parent, Vector3 pos, Vector3 size, Material mat)
    {
        var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = pos; go.transform.localScale = size;
        go.GetComponent<Renderer>().material = mat;
        Destroy(go.GetComponent<Collider>());
        return go;
    }
    GameObject Prim(Transform parent, PrimitiveType type, Vector3 pos, Vector3 scale, Material mat)
    {
        var go = GameObject.CreatePrimitive(type);
        go.transform.SetParent(parent, false);
        go.transform.localPosition = pos; go.transform.localScale = scale;
        go.GetComponent<Renderer>().material = mat;
        Destroy(go.GetComponent<Collider>());
        return go;
    }
    GameObject Char(Vector3 pos, Color cor, string nome, float escala = 1f)
    {
        var root = new GameObject(nome.Length > 0 ? nome : "char");
        root.transform.position = pos; root.transform.localScale = Vector3.one * escala;
        Prim(root.transform, PrimitiveType.Capsule, new Vector3(0, .85f, 0),
             new Vector3(.64f, .58f, .64f), Solid(cor));
        Prim(root.transform, PrimitiveType.Sphere, new Vector3(0, 1.62f, 0),
             Vector3.one * .54f, Solid(new Color(.92f, .76f, .62f)));
        Prim(root.transform, PrimitiveType.Sphere, new Vector3(0, 1.78f, 0),
             new Vector3(.58f, .4f, .58f), Solid(cor * .55f));
        foreach (float lado in new[] { -1f, 1f })
        {
            var braco = Prim(root.transform, PrimitiveType.Capsule,
                new Vector3(.42f * lado, .95f, 0), new Vector3(.22f, .36f, .22f), Solid(cor));
            braco.transform.localRotation = Quaternion.Euler(0, 0, 18f * lado);
        }
        var sombra = Prim(root.transform, PrimitiveType.Cylinder, new Vector3(0, .03f, 0),
            new Vector3(.9f, .01f, .9f), Solid(new Color(0, 0, 0, .35f)));
        sombra.GetComponent<Renderer>().material.SetFloat("_Mode", 3);
        if (nome.Length > 0)
        {
            var lb = new GameObject("nome"); lb.transform.SetParent(root.transform, false);
            lb.transform.localPosition = new Vector3(0, 2.15f, 0);
            var tm = lb.AddComponent<TextMesh>();
            tm.text = nome; tm.fontSize = 64; tm.characterSize = .045f;
            tm.anchor = TextAnchor.MiddleCenter;
            tm.color = nome == "H4YZ1N" ? new Color(.5f, 1f, .5f) : new Color(1f, .85f, .4f);
            lb.AddComponent<Billboard>();
        }
        return root;
    }
    void BuildWorld()
    {
        RenderSettings.ambientLight = new Color(.75f, .8f, .9f) * .6f;
        RenderSettings.fog = true;
        RenderSettings.fogColor = new Color(.6f, .72f, .88f);
        RenderSettings.fogDensity = .004f;
        var sunGo = new GameObject("Sol");
        var sun = sunGo.AddComponent<Light>();
        sun.type = LightType.Directional; sun.shadows = LightShadows.Soft;
        sunGo.transform.rotation = Quaternion.Euler(52, -35, 0);
        var camGo = new GameObject("Camera");
        cam = camGo.AddComponent<Camera>();
        cam.fieldOfView = 55f; cam.backgroundColor = new Color(.45f, .65f, .9f);
        camGo.AddComponent<AudioListener>();

        groundMat = new Material(Shader.Find("Standard"));
        groundMat.SetFloat("_Glossiness", .05f);
        var ground = Prim(transform, PrimitiveType.Plane, new Vector3(130, 0, 95),
            new Vector3(26f, 1f, 19f), groundMat);

        var wall = Mat("medieval_blocks_06", new Color(1.05f, .94f, .8f), 2f);
        var wood = Mat("medieval_wood", new Color(.9f, .75f, .6f), 2f);
        var roof = Mat("red_slate_roof_tiles_01", new Color(1.15f, .62f, .5f), 3f);
        var stone = Mat("stone_wall", Color.white, 2f);
        for (int i = 0; i < 46; i++)
        {
            float ang = Mathf.PI * 2f * i / 46f;
            float raio = 16f + (i % 3) * 7f;
            float hx = 130f + Mathf.Cos(ang) * raio * 1.25f;
            float hz = 95f + Mathf.Sin(ang) * raio;
            var h = new GameObject("casa"); h.transform.position = new Vector3(hx, 0, hz);
            h.transform.rotation = Quaternion.Euler(0, -ang * Mathf.Rad2Deg + 90f, 0);
            Box(h.transform, new Vector3(0, 1.6f, 0), new Vector3(4.4f, 3.2f, 3.6f), wall);
            var telhado = Box(h.transform, new Vector3(0, 4.15f, 0), new Vector3(5f, 1.9f, 4.2f), roof);
            telhado.transform.localRotation = Quaternion.Euler(0, 0, 0);
            Box(h.transform, new Vector3(0, 1.05f, 1.85f), new Vector3(.95f, 2.1f, .12f), wood);
            Box(h.transform, new Vector3(-1.35f, 1.9f, 1.85f), new Vector3(.8f, .9f, .1f), Glow());
            Box(h.transform, new Vector3(1.35f, 1.9f, 1.85f), new Vector3(.8f, .9f, .1f), Glow());
            Box(h.transform, new Vector3(0, .35f, 0), new Vector3(4.7f, .7f, 3.9f), stone);
            Box(h.transform, new Vector3(-2.05f, 1.6f, 1.82f), new Vector3(.28f, 3.2f, .14f), wood);
            Box(h.transform, new Vector3(2.05f, 1.6f, 1.82f), new Vector3(.28f, 3.2f, .14f), wood);
            Box(h.transform, new Vector3(0, 3.05f, 1.82f), new Vector3(4.4f, .28f, .14f), wood);
            Box(h.transform, new Vector3(1.4f, 4.9f, -.6f), new Vector3(.55f, 1.3f, .55f), stone);
            houses.Add(new Vector3(hx, 0, hz));
        }
        Prim(transform, PrimitiveType.Cylinder, new Vector3(130, .4f, 95),
             new Vector3(5.4f, .4f, 5.4f), stone);
        var agua = Prim(transform, PrimitiveType.Cylinder, new Vector3(130, .85f, 95),
            new Vector3(4.2f, .12f, 4.2f), Solid(new Color(.15f, .5f, 1f, .85f)));
        agua.GetComponent<Renderer>().material.SetFloat("_Glossiness", .85f);
        Prim(transform, PrimitiveType.Cylinder, new Vector3(130, .06f, 95),
             new Vector3(26f, .06f, 26f), stone);
        foreach (float lado in new[] { -1f, 1f })
        {
            Box(transform, new Vector3(130 + 22f * lado, .05f, 95), new Vector3(20, .1f, 4.5f), stone);
            Box(transform, new Vector3(130, .05f, 95 + 20f * lado), new Vector3(4.5f, .1f, 18), stone);
        }
        Color[] flores = { new Color(.95f,.3f,.4f), new Color(1,.75f,.25f),
                           new Color(.85f,.4f,.9f), Color.white };
        for (int i = 0; i < 8; i++)
        {
            float a = Mathf.PI * 2f * i / 8f + .4f;
            float bx = 130 + Mathf.Cos(a) * 6.5f, bz = 95 + Mathf.Sin(a) * 6.5f;
            Box(transform, new Vector3(bx, .45f, bz), new Vector3(1.8f, .18f, .55f), wood);
            Box(transform, new Vector3(bx, .35f, bz + .8f), new Vector3(1.5f, .5f, .5f), wood);
            for (int j = 0; j < 4; j++)
                Prim(transform, PrimitiveType.Sphere,
                     new Vector3(bx - .55f + j * .37f, .72f, bz + .8f),
                     Vector3.one * .34f, Solid(flores[j]));
        }
        for (int i = 0; i < 6; i++)
        {
            float a = Mathf.PI * 2f * i / 6f;
            float ex = 130 + Mathf.Cos(a) * 11f, ez = 95 + Mathf.Sin(a) * 11f;
            Box(transform, new Vector3(ex, 2.2f, ez), new Vector3(.14f, 4.4f, .14f), wood);
            Box(transform, new Vector3(ex, 3.4f, ez), new Vector3(1.1f, 1.7f, .08f),
                Solid(new Color(.12f, .25f, .75f)));
            Box(transform, new Vector3(ex, 3.4f, ez + .06f), new Vector3(.22f, 1.1f, .04f), Glow());
        }
        for (int i = 0; i < 10; i++)
        {
            float a = Mathf.PI * 2f * i / 10f;
            float px = 130 + Mathf.Cos(a) * 9f, pz = 95 + Mathf.Sin(a) * 9f;
            Box(transform, new Vector3(px, 1.5f, pz), new Vector3(.16f, 3f, .16f), wood);
            Box(transform, new Vector3(px, 3.15f, pz), new Vector3(.42f, .5f, .42f), Glow());
        }
        var trunk = Solid(new Color(.35f, .22f, .12f));
        for (int i = 0; i < 260; i++)
        {
            float x = 4f + (float)rng.NextDouble() * 252f;
            float z = 4f + (float)rng.NextDouble() * 182f;
            if (new Vector2(x - 130, z - 95).magnitude < 30f) continue;
            var t = new GameObject("arvore"); t.transform.position = new Vector3(x, 0, z);
            Box(t.transform, new Vector3(0, .9f, 0), new Vector3(.35f, 1.8f, .35f), trunk);
            for (int j = 0; j < 3; j++)
            {
                Color c = i % 7 == 0 ? new Color(.85f, .45f, .12f)
                    : new Color(.1f + j * .04f, .42f + j * .08f, .14f);
                float r = (1.25f - j * .28f) * 2f;
                Prim(t.transform, PrimitiveType.Sphere, new Vector3(0, 2.3f + j * .85f, 0),
                     Vector3.one * r, Solid(c));
            }
        }
        var npcDefs = new[] {
            new object[]{"Ancia Luma", new Color(.6f,.4f,.9f), new Vector3(127,0,90)},
            new object[]{"Banco", new Color(.2f,.35f,.9f), new Vector3(124,0,88)},
            new object[]{"Comerciante", new Color(.9f,.65f,.25f), new Vector3(136,0,88)},
            new object[]{"Ferreiro", new Color(.5f,.3f,.2f), new Vector3(138,0,101)},
            new object[]{"Guarda", new Color(.35f,.4f,.5f), new Vector3(122,0,101)}};
        foreach (var d in npcDefs)
        {
            Char((Vector3)d[2], (Color)d[1], (string)d[0]);
            npcs.Add(new Npc { Nome = (string)d[0], Pos = (Vector3)d[2] });
        }
        for (int i = 0; i < 90; i++)
        {
            float x = 8f + (float)rng.NextDouble() * 244f;
            float z = 8f + (float)rng.NextDouble() * 174f;
            if (new Vector2(x - 130, z - 95).magnitude < 34f) { x = 30 + i; z = 30; }
            SpawnEnemy(i % 7, new Vector3(x, 0, z));
        }
        SpawnEnemy(7, new Vector3(238, 0, 168));
        player = Char(pPos, new Color(.15f, .45f, .95f), "H4YZ1N");
        sword = Box(player.transform, new Vector3(.55f, 1f, .25f),
                    new Vector3(.09f, 1.05f, .16f), Solid(new Color(.85f, .88f, .95f)));
        sword.transform.localRotation = Quaternion.Euler(35, 0, -25);
    }
    void SpawnEnemy(int tipo, Vector3 pos)
    {
        var d = Types[tipo];
        var node = Char(pos, d.Cor, d.Nome, tipo == 7 ? 2.6f : 1f);
        enemies.Add(new Enemy { Node = node, Tipo = tipo, Hp = d.Hp, HpMax = d.Hp,
            Dmg = d.Dmg, Xp = d.Xp, Home = pos });
    }

    // ---------- HUD (layout da referencia) ----------
    Font fonte;
    RectTransform Panel(Transform parent, Vector2 anchorMin, Vector2 anchorMax,
                        Vector2 offMin, Vector2 offMax)
    {
        var go = new GameObject("painel"); go.transform.SetParent(parent, false);
        var img = go.AddComponent<Image>();
        img.color = new Color(.08f, .06f, .04f, .82f);
        var rt = go.GetComponent<RectTransform>();
        rt.anchorMin = anchorMin; rt.anchorMax = anchorMax;
        rt.offsetMin = offMin; rt.offsetMax = offMax;
        return rt;
    }
    Text Label(Transform parent, string texto, Vector2 pos, int tam, Color cor)
    {
        var go = new GameObject("label"); go.transform.SetParent(parent, false);
        var t = go.AddComponent<Text>();
        t.text = texto; t.font = fonte; t.fontSize = tam; t.color = cor;
        t.horizontalOverflow = HorizontalWrapMode.Overflow;
        t.verticalOverflow = VerticalWrapMode.Overflow;
        var rt = go.GetComponent<RectTransform>();
        rt.anchorMin = rt.anchorMax = new Vector2(0, 1);
        rt.pivot = new Vector2(0, 1);
        rt.anchoredPosition = new Vector2(pos.x, -pos.y);
        rt.sizeDelta = new Vector2(460, 90);
        var sh = go.AddComponent<Shadow>();
        sh.effectColor = Color.black; sh.effectDistance = new Vector2(1, -1);
        return t;
    }
    void Round(Transform parent, string texto, Vector2 anchor, Vector2 pos, float tam,
               Color cor, int fonteTam)
    {
        var go = new GameObject("botao"); go.transform.SetParent(parent, false);
        var img = go.AddComponent<Image>(); img.color = cor;
        var rt = go.GetComponent<RectTransform>();
        rt.anchorMin = rt.anchorMax = anchor; rt.pivot = new Vector2(.5f, .5f);
        rt.anchoredPosition = pos; rt.sizeDelta = new Vector2(tam, tam);
        var t = Label(go.transform, texto, Vector2.zero, fonteTam, Color.white);
        var trt = t.GetComponent<RectTransform>();
        trt.anchorMin = Vector2.zero; trt.anchorMax = Vector2.one;
        trt.pivot = new Vector2(.5f, .5f); trt.offsetMin = trt.offsetMax = Vector2.zero;
        t.alignment = TextAnchor.MiddleCenter;
    }
    void BuildHud()
    {
        fonte = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        var canvasGo = new GameObject("HUD");
        var canvas = canvasGo.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        var scaler = canvasGo.AddComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1280, 720);
        scaler.matchWidthOrHeight = .5f;
        var root = canvasGo.transform;
        var st = Panel(root, new Vector2(0, 1), new Vector2(0, 1),
                       new Vector2(14, -88), new Vector2(314, -10));
        Label(st, "Lv. " + level + "  H4YZ1N", new Vector2(72, 6), 19, new Color(1, .9f, .6f));
        var retrato = Panel(st, new Vector2(0, 1), new Vector2(0, 1),
                            new Vector2(10, -60), new Vector2(58, -12));
        retrato.GetComponent<Image>().color = new Color(.15f, .45f, .95f);
        Label(retrato, "H4", new Vector2(11, 12), 20, Color.white);
        Panel(st, new Vector2(0, 1), new Vector2(0, 1), new Vector2(72, -51), new Vector2(282, -34))
            .GetComponent<Image>().color = new Color(.15f, .05f, .05f);
        barHp = Panel(st, new Vector2(0, 1), new Vector2(0, 1), new Vector2(72, -51), new Vector2(282, -34));
        barHp.GetComponent<Image>().color = new Color(.9f, .12f, .12f);
        barHp.pivot = new Vector2(0, .5f); barHp.anchoredPosition = new Vector2(72, -42.5f);
        lblHp = Label(st, "", new Vector2(140, 34), 14, Color.white);
        Panel(st, new Vector2(0, 1), new Vector2(0, 1), new Vector2(72, -70), new Vector2(282, -55))
            .GetComponent<Image>().color = new Color(.04f, .06f, .18f);
        barMp = Panel(st, new Vector2(0, 1), new Vector2(0, 1), new Vector2(72, -70), new Vector2(282, -55));
        barMp.GetComponent<Image>().color = new Color(.15f, .4f, 1f);
        barMp.pivot = new Vector2(0, .5f); barMp.anchoredPosition = new Vector2(72, -62.5f);
        lblMp = Label(st, "", new Vector2(140, 55), 13, Color.white);
        lblTop = Label(root, "", Vector2.zero, 15, new Color(.8f, 1f, .8f));
        var topRt = lblTop.GetComponent<RectTransform>();
        topRt.anchorMin = topRt.anchorMax = new Vector2(.5f, 1);
        topRt.pivot = new Vector2(.5f, 1); topRt.anchoredPosition = new Vector2(0, -8);
        topRt.sizeDelta = new Vector2(560, 24); lblTop.alignment = TextAnchor.MiddleCenter;
        var ms = Panel(root, new Vector2(0, 1), new Vector2(0, 1),
                       new Vector2(14, -224), new Vector2(264, -96));
        Label(ms, "Missoes", new Vector2(12, 8), 17, new Color(1, .85f, .5f));
        lblMission = Label(ms, "", new Vector2(12, 34), 14, Color.white);
        var mm = Panel(root, new Vector2(1, 1), new Vector2(1, 1),
                       new Vector2(-234, -128), new Vector2(-14, -10));
        Label(mm, "Cidade Central", new Vector2(62, 4), 15, new Color(1, .9f, .6f));
        minimapTex = new Texture2D(100, 41);
        var mmGo = new GameObject("minimapa"); mmGo.transform.SetParent(mm, false);
        minimapImg = mmGo.AddComponent<RawImage>(); minimapImg.texture = minimapTex;
        var mmRt = mmGo.GetComponent<RectTransform>();
        mmRt.anchorMin = mmRt.anchorMax = new Vector2(0, 1); mmRt.pivot = new Vector2(0, 1);
        mmRt.anchoredPosition = new Vector2(10, -28); mmRt.sizeDelta = new Vector2(200, 82);
        var inv = Panel(root, new Vector2(1, 1), new Vector2(1, 1),
                        new Vector2(-234, -284), new Vector2(-14, -136));
        Label(inv, "Inventario", new Vector2(70, 6), 16, new Color(1, .85f, .5f));
        lblInv = Label(inv, "", new Vector2(14, 34), 15, Color.white);
        var ch = Panel(root, new Vector2(.5f, 0), new Vector2(.5f, 0),
                       new Vector2(-230, 10), new Vector2(230, 126));
        Label(ch, "Padrao   Global   Comercio   Guild   Party",
              new Vector2(14, 6), 14, new Color(.9f, .85f, .7f));
        lblChat = Label(ch, "", new Vector2(14, 28), 13, Color.white);
        lblChat.GetComponent<RectTransform>().sizeDelta = new Vector2(432, 58);
        Label(ch, "Digite sua mensagem...", new Vector2(14, 86), 13, new Color(.7f, .7f, .7f));
        Round(root, "▲▼◀▶", new Vector2(0, 0), new Vector2(100, 112), 120,
              new Color(.1f, .1f, .12f, .45f), 20);
        Round(root, "⚔", new Vector2(1, 0), new Vector2(-66, 74), 84,
              new Color(.35f, .22f, .08f, .85f), 44);
        Round(root, "Fogo", new Vector2(1, 0), new Vector2(-150, 126), 56,
              new Color(.75f, .25f, .08f, .85f), 15);
        Round(root, "❄", new Vector2(1, 0), new Vector2(-78, 154), 56,
              new Color(.15f, .4f, .85f, .85f), 30);
        Round(root, "✚", new Vector2(1, 0), new Vector2(-173, 73), 50,
              new Color(.7f, .15f, .2f, .85f), 28);
        RefreshHud();
    }
    void DrawMinimap()
    {
        int w = 100, h = 41;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                minimapTex.SetPixel(x, y, new Color(.25f, .55f, .3f));
        for (int y = 13; y < 28; y++)
            for (int x = 40; x < 60; x++)
                minimapTex.SetPixel(x, y, new Color(.75f, .7f, .6f));
        int px = Mathf.Clamp((int)(pPos.x / World.x * w), 0, w - 1);
        int pz = Mathf.Clamp((int)(pPos.z / World.y * h), 0, h - 1);
        minimapTex.SetPixel(px, pz, new Color(1, .25f, .2f));
        minimapTex.SetPixel(w / 2, h / 2, new Color(.2f, .5f, 1f));
        minimapTex.Apply();
    }
    void Log(string msg)
    {
        chat.Add(msg);
        while (chat.Count > 3) chat.RemoveAt(0);
        if (lblChat != null) lblChat.text = string.Join("\n", chat.ToArray());
    }
    void RefreshHud()
    {
        if (lblHp == null) return;
        barHp.sizeDelta = new Vector2(210f * Mathf.Clamp01(hp / hpMax), barHp.sizeDelta.y);
        barMp.sizeDelta = new Vector2(210f * Mathf.Clamp01(mp / mpMax), barMp.sizeDelta.y);
        lblHp.text = (int)hp + " / " + (int)hpMax;
        lblMp.text = (int)mp + " / " + (int)mpMax;
        lblTop.text = Mathf.RoundToInt(1f / Mathf.Max(Time.deltaTime, .0001f)) +
            " FPS · Unity · " + Regions[Mathf.Max(curRegion, 0), 1] +
            " · (" + (int)pPos.x + ", " + (int)pPos.z + ", 7)";
        lblMission.text = "A Caca ao Dragao\nElimine criaturas (" +
            Mathf.Min(kills, 50) + "/50)\n\nDiaria: Cacador\n☐ Fale com a Ancia Luma";
        lblInv.text = "⚔ Espada   🛡 Escudo\n🪖 Elmo     🥋 Armadura\n💍 Anel     👢 Botas\n🧪 Pocao x" +
            potions + "   🪙 " + gold;
        DrawMinimap();
    }

    // ---------- gameplay ----------
    void Update()
    {
        float dt = Time.deltaTime;
        atkCd = Mathf.Max(0, atkCd - dt); hurtCd = Mathf.Max(0, hurtCd - dt);
        for (int i = 0; i < 3; i++) skillCd[i] = Mathf.Max(0, skillCd[i] - dt);
        mp = Mathf.Min(mpMax, mp + dt * 2f);
        HandleTouch();
        Vector2 dir = Vector2.zero;
        if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) dir.x -= 1;
        if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) dir.x += 1;
        if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) dir.y -= 1;
        if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) dir.y += 1;
        if (joy.magnitude > .15f) dir = joy;
        if (dir.magnitude > .01f)
        {
            dir = dir.normalized;
            Vector3 novo = pPos + new Vector3(dir.x, 0, dir.y) * 9f * dt;
            novo.x = Mathf.Clamp(novo.x, 3f, World.x - 3f);
            novo.z = Mathf.Clamp(novo.z, 3f, World.y - 3f);
            foreach (var h in houses)
                if (new Vector2(novo.x - h.x, novo.z - h.z).magnitude < 3.1f) novo = pPos;
            pPos = novo;
            facing = new Vector3(dir.x, 0, dir.y);
            player.transform.rotation = Quaternion.LookRotation(facing);
        }
        player.transform.position = pPos +
            Vector3.up * Mathf.Abs(Mathf.Sin(Time.time * 7f)) * .06f;
        cam.transform.position = pPos + new Vector3(0, 18.5f, 12.5f);
        cam.transform.LookAt(pPos + new Vector3(0, 0, -2));
        ApplyRegion(RegionAt(pPos));
        UpdateEnemies(dt);
        if (Input.GetKey(KeyCode.Space)) Attack();
        if (Input.GetKeyDown(KeyCode.Alpha1)) Skill(0);
        if (Input.GetKeyDown(KeyCode.Alpha2)) Skill(1);
        if (Input.GetKeyDown(KeyCode.Alpha3)) Skill(2);
        if (Input.GetKeyDown(KeyCode.Q)) Potion();
        if (Input.GetKeyDown(KeyCode.E)) Talk();
        RefreshHud();
    }
    void HandleTouch()
    {
        foreach (var t in Input.touches)
        {
            Vector2 p = t.position;
            if (t.phase == TouchPhase.Began)
            {
                if (p.x < Screen.width * .32f && p.y < Screen.height * .55f)
                { joyId = t.fingerId; joyOrigin = p; }
                else if (p.x > Screen.width * .86f && p.y < Screen.height * .28f) Attack();
                else if (p.x > Screen.width * .80f && p.y < Screen.height * .38f) Skill(0);
                else if (p.x > Screen.width * .74f && p.y < Screen.height * .20f) Potion();
                else Talk();
            }
            else if (t.phase == TouchPhase.Moved && t.fingerId == joyId)
            {
                joy = (p - joyOrigin) / 70f;
                if (joy.magnitude > 1f) joy = joy.normalized;
                joy.y = -joy.y;
            }
            else if ((t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled)
                     && t.fingerId == joyId)
            { joyId = -1; joy = Vector2.zero; }
        }
    }
    void UpdateEnemies(float dt)
    {
        foreach (var e in enemies)
        {
            if (!e.Alive)
            {
                e.Respawn -= dt;
                if (e.Respawn <= 0)
                {
                    e.Alive = true; e.Hp = e.HpMax;
                    e.Node.SetActive(true); e.Node.transform.position = e.Home;
                }
                continue;
            }
            float dist = Vector3.Distance(e.Node.transform.position, pPos);
            e.Cd = Mathf.Max(0, e.Cd - dt);
            if (dist < 26f && dist > 1.7f)
            {
                Vector3 d = (pPos - e.Node.transform.position).normalized;
                e.Node.transform.position += d * dt * (e.Tipo == 7 ? 2.2f : 3.4f);
                e.Node.transform.rotation = Quaternion.LookRotation(d);
            }
            else if (dist <= 1.9f && e.Cd <= 0 && hurtCd <= 0)
            {
                e.Cd = 1.1f; hurtCd = .35f;
                hp -= e.Dmg;
                Log(Types[e.Tipo].Nome + " te acertou (-" + (int)e.Dmg + " HP)");
                if (hp <= 0)
                {
                    hp = hpMax; mp = mpMax; pPos = new Vector3(130, 0, 104);
                    gold = Mathf.Max(0, gold - 50);
                    Log("Voce caiu e renasceu na Cidade Central (-50 ouro).");
                    Save();
                }
            }
        }
    }
    Enemy Nearest(float maxDist)
    {
        Enemy best = null; float bd = maxDist;
        foreach (var e in enemies)
        {
            if (!e.Alive) continue;
            float d = Vector3.Distance(e.Node.transform.position, pPos);
            if (d < bd) { bd = d; best = e; }
        }
        return best;
    }
    void Damage(Enemy e, float dmg)
    {
        e.Hp -= dmg;
        e.Node.transform.position += facing * .5f;
        if (e.Hp > 0) return;
        e.Alive = false; e.Respawn = 30f; e.Node.SetActive(false);
        kills++;
        int ganhoXp = e.Xp, ganhoOuro = ganhoXp / 2 + 5;
        xp += ganhoXp; gold += ganhoOuro;
        if (rng.NextDouble() < .3) potions++;
        Log("Derrotou " + Types[e.Tipo].Nome + "! +" + ganhoXp + " XP +" + ganhoOuro + " ouro");
        while (xp >= level * 100)
        {
            xp -= level * 100; level++;
            hpMax += 18; mpMax += 6; hp = hpMax; mp = mpMax;
            Log("Nivel " + level + "! HP/MP restaurados.");
        }
        Save();
    }
    void Attack()
    {
        if (atkCd > 0) return;
        atkCd = .45f;
        sword.transform.localRotation = Quaternion.Euler(35, 0, -110);
        Invoke("ResetSword", .14f);
        var e = Nearest(3.4f);
        if (e != null) Damage(e, 16f + level * 3f + (float)rng.NextDouble() * 8f);
    }
    void ResetSword() { sword.transform.localRotation = Quaternion.Euler(35, 0, -25); }
    void Skill(int i)
    {
        if (skillCd[i] > 0) return;
        if (i == 0 && mp >= 12f)
        {
            mp -= 12f; skillCd[i] = 2.5f; Log("🔥 Explosao de fogo!");
            foreach (var e in enemies)
                if (e.Alive && Vector3.Distance(e.Node.transform.position, pPos) < 7f)
                    Damage(e, 30f + level * 4f);
        }
        else if (i == 1 && mp >= 16f)
        {
            var e = Nearest(14f);
            if (e == null) return;
            mp -= 16f; skillCd[i] = 3.5f; Log("❄ Lanca de gelo!");
            Damage(e, 45f + level * 5f);
        }
        else if (i == 2 && mp >= 20f)
        {
            mp -= 20f; skillCd[i] = 6f;
            hp = Mathf.Min(hpMax, hp + 55f); Log("✨ Cura +55 HP");
        }
    }
    void Potion()
    {
        if (potions > 0 && hp < hpMax)
        {
            potions--; hp = Mathf.Min(hpMax, hp + 60f);
            Log("🧪 Pocao usada (+60 HP). Restam " + potions + ".");
        }
    }
    void Talk()
    {
        foreach (var n in npcs)
        {
            if (Vector3.Distance(n.Pos, pPos) >= 4f) continue;
            if (n.Nome == "Ancia Luma")
                Log("Ancia Luma: cace 50 criaturas e enfrente o Dragao no Vulcao (sudeste).");
            else if (n.Nome == "Comerciante")
            {
                if (gold >= 30) { gold -= 30; potions++; Log("Comerciante: pocao vendida (-30 ouro)."); }
                else Log("Comerciante: pocoes custam 30 de ouro.");
            }
            else if (n.Nome == "Ferreiro") Log("Ferreiro: sua espada esta afiada, H4YZ1N.");
            else if (n.Nome == "Banco") Log("Banco: saldo " + gold + " de ouro. Guardado com seguranca.");
            else Log("Guarda: a cidade esta segura. Fora dos muros, cuidado.");
            Save();
            return;
        }
    }
    void Save()
    {
        PlayerPrefs.SetInt("level", level); PlayerPrefs.SetInt("xp", xp);
        PlayerPrefs.SetInt("gold", gold); PlayerPrefs.SetInt("potions", potions);
        PlayerPrefs.SetInt("kills", kills);
        PlayerPrefs.SetFloat("hp_max", hpMax); PlayerPrefs.SetFloat("mp_max", mpMax);
        PlayerPrefs.Save();
    }
    void LoadSave()
    {
        if (!PlayerPrefs.HasKey("level")) return;
        level = PlayerPrefs.GetInt("level", level); xp = PlayerPrefs.GetInt("xp", 0);
        gold = PlayerPrefs.GetInt("gold", gold); potions = PlayerPrefs.GetInt("potions", potions);
        kills = PlayerPrefs.GetInt("kills", 0);
        hpMax = PlayerPrefs.GetFloat("hp_max", hpMax);
        mpMax = PlayerPrefs.GetFloat("mp_max", mpMax);
        hp = hpMax; mp = mpMax;
    }
}

public class Billboard : MonoBehaviour
{
    void LateUpdate()
    {
        if (Camera.main != null)
            transform.rotation = Camera.main.transform.rotation;
    }
}
