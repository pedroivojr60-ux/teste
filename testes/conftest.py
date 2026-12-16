"""Todo teste usa uma pasta de dados nova e temporária: nada toca a pasta dados/ de verdade."""
import pytest

from lid import gate, memoria, servidor


@pytest.fixture(autouse=True)
def dados_temporarios(monkeypatch, tmp_path):
    pasta = tmp_path / "dados"
    pasta.mkdir()
    permitida = tmp_path / "permitida"
    permitida.mkdir()
    monkeypatch.setattr(memoria, "PASTA_DADOS", pasta)
    monkeypatch.setattr(memoria, "ARQUIVO", pasta / "memoria.db")
    (pasta / "config.toml").write_text(f"pastas = ['{permitida}']\nlimite_diario_usd = 0.50\n", encoding="utf-8")
    gate.PARADO.clear()
    # nos testes, o próprio convite já vale como sessão (como se a senha tivesse sido digitada)
    servidor.SESSOES.add(servidor.TOKEN)
    yield {"dados": pasta, "permitida": permitida}
    gate.PARADO.clear()
