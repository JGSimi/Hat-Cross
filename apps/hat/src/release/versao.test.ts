import { describe, expect, it } from 'vitest';
import pacote from '../../package.json';
import tauriConf from '../../src-tauri/tauri.conf.json';
import cargoToml from '../../src-tauri/Cargo.toml?raw';

// Critérios do OBJETIVO.md (raiz do repo): a release sai com a versão certa
// em todo lugar. As 2.2.2 a 2.4.0 saíram com o código da 2.2.1.

const versaoDoCargo = (toml: string): string | undefined =>
  /^version\s*=\s*"([^"]+)"/m.exec(toml)?.[1];

describe('versão do app', () => {
  it('é a mesma no package.json, no tauri.conf.json e no Cargo.toml', () => {
    expect(tauriConf.version).toBe(pacote.version);
    expect(versaoDoCargo(cargoToml)).toBe(pacote.version);
  });

  it.todo('a tag hat-app-vX.Y.Z precisa bater com a versão do código para a release sair');
  it.todo('o latest.json lista Mac Apple Silicon, Mac Intel e Windows, cada um com assinatura e link da própria release');
  it.todo('o endereço do updater sempre devolve o latest.json do app, nunca o do Beta ou do Flash');
  it.todo('a release traz os instaladores das três plataformas');
});
