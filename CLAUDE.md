# Hat-Cross

App atual: `apps/hat` (Tauri v2). Comandos e regras de arquitetura em `apps/hat/README.md`. Release só pela tag `hat-app-vX.Y.Z` (workflow "Hat (app)"), com o ok do João.

## Como trabalhar neste repo (fluxo por objetivo)

- O que estamos construindo agora está em `OBJETIVO.md`. Leia antes de qualquer coisa. Cada critério de "Pronto quando" aponta pro teste que o prova.
- Trabalho só está pronto quando o bloco ```verifica do OBJETIVO.md passa. O hook Stop roda esse bloco quando você tenta encerrar e te segura se estiver vermelho. Corrija a causa, nunca o teste.
- Parou de propósito pra pedir decisão do João (produto, dinheiro, dado de cliente, coisa sem volta)? Traga a pergunta com a sua recomendação e termine com `[PRECISA-DO-JOAO]`. Não use isso pra fugir de vermelho.
- Teste primeiro: o critério vira teste falhando antes do código.
- Programação funcional + DDD: regra de negócio em função pura no domínio; banco, rede e tela na borda.
- Nada de push na main, force-push, `--no-verify`, `--admin` ou desligar hook. Tudo entra por PR com CI verde.
- Só o maestro edita `OBJETIVO.md`. Decisão da tarefa vai na issue.
- No máximo Opus em esforço médio, e no máximo um revisor por PR.
- Merge, deploy e migração em produção: só com o ok do João.
- Nunca mande comando pro João rodar.
