# Gerar o app para iPhone

O Godot não exporta para iOS a partir do Windows. É preciso um Mac com Xcode.

1. Instale Godot 4.7 e os _export templates_ (Editor > Gerenciar Templates de Exportação).
2. Abra o projeto, vá em Projeto > Exportar, preset **iOS**, e preencha o _App Store Team ID_
   (conta Apple Developer) e, se quiser, o identificador `com.loosecontrol.game`.
3. Exporte; abra o `.xcodeproj` gerado no Xcode, escolha o iPhone e rode.
4. Conta gratuita instala por 7 dias; para distribuir, é necessária a conta paga.

Offline: o preset não pede permissão de rede e o projeto não contém código de rede.
Esta exportação ainda não foi executada nem testada em um aparelho.
