# H4 Mirage Launcher iOS v2 — por H4YZ1N

Mirage Realms é cliente Java desktop (JRE 21, LWJGL) e Android (APK, com.foxcake.mirage.android).
Não existe versão iOS oficial e, sem código-fonte, não há port: iOS bloqueia JIT,
não executa APK/.so Android nem as nativas LWJGL do desktop. Emulador Android/Java
jogável dentro de IPA assinado no ESign não é viável.

O que este IPA faz de verdade:
1. JOGAR via stream: cola a URL do stream do teu PC/nuvem (PC roda Java 21 + Mirage.jar
   oficial + Sunshine; ou serviço de nuvem) e abre tela cheia, login/cookies salvos.
2. Treino offline original (tile RPG por código, refeito — NÃO é o Mirage, sem assets dele).
3. Verificador: importa Mirage.jar/APK, lê a estrutura ZIP (.class/.dex/nativas) e explica o limite.
4. Links oficiais de download/Java/Google Play.

Logo própria. Nenhum asset do jogo embutido/copiado.
Build: GitHub Actions macos-latest, IPA sem assinatura (ESign), Release ios-ipa.
