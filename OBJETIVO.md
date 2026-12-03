# Objetivo: a próxima versão do Hat chega em todo mundo que já tem o app

Estado: em andamento
Voltas máximas: 3

## Meta
A próxima versão sai com os instaladores e o latest.json certos, e quem está parado na 2.2.1 (Mac e Windows) atualiza sozinho, sem baixar nada à mão.

## Pronto quando
- [x] A versão é a mesma no package.json, no tauri.conf.json e no Cargo.toml do app. → `apps/hat/src/release/versao.test.ts`
- [ ] A release só sai quando a tag `hat-app-vX.Y.Z` bate com a versão do código (as 2.2.2 a 2.4.0 saíram com o código da 2.2.1). → função pura em `apps/hat/src/domain/release/`, testada em `apps/hat/src/release/versao.test.ts`, e chamada como passo que barra o `hat-app-release.yml` (pendente)
- [ ] O latest.json da release lista as três plataformas (`darwin-aarch64`, `darwin-x86_64`, `windows-x86_64`), cada uma com assinatura e link pra própria tag. → mesma função de validação + passo no `hat-app-release.yml` depois de montar o latest.json (pendente)
- [ ] O endereço que o updater consulta sempre devolve o latest.json do app, nunca o de uma release do Beta ou do Flash. → teste do endpoint no `tauri.conf.json` + passo no workflow (pendente)
- [ ] A release tem os instaladores das três plataformas (.dmg arm64, .dmg x64, -setup.exe). → validação da lista de assets + passo no workflow (pendente)
- [ ] Um Hat 2.2.1 instalado atualiza sozinho pra versão nova. → conferência manual depois da release, com o ok do João, registrada na issue. O hook não cobre este item: só marca depois de conferir (pendente)

## Limites
- Release só por tag `hat-app-vX.Y.Z`, e tag só com o ok do João.
- Merge, release e qualquer coisa publicada pros usuários só com o ok do João.
- Chave minisign, segredos do Firebase e da Stripe nunca entram em código, commit, issue ou neste arquivo.
- Domínio TS (`src/domain`) não importa Tauri; `hat-core` não depende de Tauri.

## Fora do escopo
- Assinatura paga da Apple ou da Microsoft.
- Features novas do app.
- O Hat Flash antigo (`apps/hat-flash`) e o Hat Beta.

## Verificação
```verifica
# Instala as dependências só na primeira vez.
[ -d apps/hat/node_modules ] || npm --prefix apps/hat ci
cd apps/hat && npx tsc --noEmit
cd apps/hat && npx vitest run
cd apps/hat/src-tauri/crates/hat-core && cargo test
# Builds de macOS e Windows e o smoke do Windows ficam no CI (lentos demais pro hook).
```

## Decisões tomadas
- 03/12: meta do João mantida: próxima versão com instaladores e latest.json certos, updater saindo da 2.2.1.
- 03/12: teste no Vitest sozinho não prova a release: cada critério de release vira função pura testada e passo que barra o workflow (achado da revisão).
- 03/12: o hook roda tipos, Vitest e os testes Rust do hat-core; builds e smoke ficam no CI.
- 03/12: ponto de partida conferido na release 2.5.0: o latest.json só lista Windows e não tem o .dmg de Apple Silicon. Ou seja, Mac ainda não atualiza sozinho.
