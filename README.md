# LooseControl

Jogo mobile offline para iPhone, sem anúncios, com jogabilidade inspirada em Mob Control e
personagens, arte e sons originais (todo o áudio é sintetizado por `tools/gerar_audio.py`).

- Engine: Godot 4.7 (renderizador Compatibility), tela em retrato.
- Sem código de rede, sem SDK de anúncios ou análise. O progresso fica em `user://loosecontrol.cfg`.
- Abrir `project.godot` no Godot e executar (F5). Mouse: arrastar para mover, segurar para atirar.

## Estrutura

| Arquivo             | Papel                                                             |
| ------------------- | ----------------------------------------------------------------- |
| `scripts/battle.gd` | Regras: tiro, portões, combate, torres de defesa, vitória/derrota |
| `scripts/levels.gd` | Fases geradas por dados (portões, inimigos, chefes, temas)        |
| `scripts/save.gd`   | Moedas, melhorias, fase atual, melhor pontuação, som              |
| `scripts/audio.gd`  | Efeitos e música (música só no menu e na loja)                    |
| `scripts/main.gd`   | Telas, entrada por toque e desenho                                |

## Testes sem interface

```
godot --headless --path . -- --bot --levels=20 --up=0
godot --path . -- --shot=saida.png --screen=play|menu|shop|pause --level=12 --t=4
```

`--bot` simula um jogador automático (não defende, só mira nos melhores portões); serve para
checar equilíbrio e regressões, não substitui jogar.

## iPhone

Veja [IOS.md](IOS.md).
