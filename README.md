# Cassino — Loteria Analytics

Painel local de análise estatística dos resultados oficiais da **Mega-Sena**, **Lotofácil** e **Quina**: histórico de concursos, probabilidades combinatórias exatas, estatísticas por janela, simulações e backtests cronológicos.

> **Aviso.** O projeto é educacional e analítico. Não faz apostas, não acessa contas de loteria e **não prevê resultados**: os sorteios são independentes e uniformes, e o histórico não altera a chance do próximo concurso. Probabilidade exata, frequência histórica e score de modelo são medidas distintas, e a interface não apresenta score como probabilidade de acerto.

## Como funciona

```
navegador ──► Nginx + React (127.0.0.1:3000) ──/api──► Fastify (interno) ──► PostgreSQL (interno)
                                                                                 ▲
                                          coletor (baixa XLSX da Caixa, a cada 6 h) ┤
                                          analisador (estatísticas, simulações, backtests) ┘
                                          CloudBeaver (127.0.0.1:8978, opcional, acesso ao banco)
```

| Serviço | Tecnologia | Porta no host |
| --- | --- | --- |
| `frontend` | React + TypeScript, servido por Nginx (que também faz proxy de `/api`) | `127.0.0.1:3000` |
| `backend` | Fastify (Node 24) | nenhuma (interna) |
| `postgres` | PostgreSQL 17 | nenhuma (interna) |
| `coletor` / `analisador` | Python 3.13 | nenhuma |
| `cloudbeaver` | CloudBeaver, cliente web de banco (opcional) | `127.0.0.1:8978` |

Tudo escuta apenas em `127.0.0.1`. Contrato da API em [docs/API.md](docs/API.md).

## Requisitos

- **Docker** com **Compose v2.24+** (Docker Desktop no Windows/macOS; Docker Engine + plugin Compose no Linux).
- Cerca de 10 GB livres em disco e as portas **3000** e **8978** livres.
- Acesso à internet na primeira execução (baixar imagens e, depois, os resultados da Caixa).

Não é necessário instalar Node, Python nem PostgreSQL: tudo roda em contêineres.

## Início rápido

```bash
git clone <URL-DO-SEU-REPOSITORIO> cassino
cd cassino
```

**Linux, macOS, WSL ou Git Bash**

```bash
./scripts/start.sh
```

**Windows (PowerShell)**

```powershell
.\scripts\start.ps1
```

Se o PowerShell bloquear scripts, use `powershell -ExecutionPolicy Bypass -File .\scripts\start.ps1`.

Depois abra **http://localhost:3000**.

O script é idempotente (pode ser executado de novo a qualquer momento) e **não apaga dados**. Ele:

1. cria o `.env` com senhas aleatórias, se ele ainda não existir (nunca sobrescreve);
2. valida o Compose e sobe o PostgreSQL;
3. sincroniza as senhas dos papéis do banco com o `.env`;
4. aplica as migrations `infra/postgres/002…006` em ordem, registradas na tabela `schema_migration`;
5. constrói as imagens e sobe o restante, aguardando todos os serviços ficarem saudáveis.

Na primeira subida o coletor baixa o histórico completo (alguns milhares de concursos por modalidade) cerca de 20 segundos após iniciar. Depois ele repete a coleta a cada 6 horas. A página **Admin** do painel permite disparar uma coleta manual.

### Manualmente (sem os scripts)

```bash
cp .env.example .env        # preencha as 4 senhas (longas e diferentes entre si)
docker compose up -d --build --wait postgres
# aplique as migrations 002..006 com psql dentro do contêiner, na ordem (veja scripts/start.sh)
docker compose up -d --build --wait
```

Os scripts existem justamente porque o init do PostgreSQL só roda em volume novo e as migrations `002…006` não são aplicadas por ele.

## Operação do dia a dia

```bash
docker compose ps                  # estado e saúde dos serviços
docker compose logs -f coletor     # acompanhar a coleta (ou backend, analisador, ...)
docker compose stop                # parar, mantendo os dados
./scripts/start.sh                 # subir de novo / aplicar atualizações após git pull
```

**Backup do banco:**

```bash
docker compose exec -T postgres pg_dump -U postgres -Fc cassino > cassino.dump
```

**Apagar tudo, inclusive os dados** (irreversível; o histórico é baixado de novo):

```bash
docker compose down -v
```

### Já tinha uma instalação antiga?

Se o `docker compose up` falhar com `password authentication failed` ou `relation "job" does not exist`, o volume do PostgreSQL foi criado por uma versão anterior ou com outro `.env`. Rode `./scripts/start.sh` (ou `start.ps1`): ele realinha as senhas e aplica as migrations que faltam, sem perder dados.

## Painéis administrativos (opcionais, somente nesta máquina)

- **CloudBeaver** — `http://localhost:8978`, já faz parte da stack. No primeiro acesso crie a conta de administrador e configure a conexão: host `postgres`, porta `5432`, banco `cassino`, usuário `cassino_inspect` (somente leitura) e a senha `INSPECT_PASSWORD` do `.env`. Alternativamente, [infra/setup_consoles.py](infra/setup_consoles.py) (requer Python 3) cria as contas de administrador do CloudBeaver e do Portainer com senhas geradas e as grava em `.env.consoles`, também ignorado pelo Git. Este script não faz parte do início rápido e não foi exercitado ao preparar esta versão.
- **Portainer CE** — stack separada, fora do ciclo de vida da aplicação: `docker compose -f infra/portainer/compose.yaml up -d` e acesse `https://localhost:9443` (certificado autoassinado). Ele monta o socket do Docker, o que dá controle total do host a quem tiver acesso; use apenas em máquina pessoal e com senha forte.

## Acesso pela rede local (opcional, desligado por padrão)

O dashboard **não tem autenticação**. Libere-o somente em rede confiável e nunca na internet.

```bash
CASSINO_LAN_IP=192.168.0.10 docker compose -f compose.yaml -f compose.lan.yaml up -d
```

No Windows, [scripts/permit-lan.ps1](scripts/permit-lan.ps1) (`-LocalIp 192.168.0.10`, como administrador) cria regras de firewall restritas à sub-rede `/24`.

## Desenvolvimento e testes

```bash
cd backend  && npm ci && npm test && npm run typecheck   # API (Vitest)
cd frontend && npm ci && npm test && npm run build       # dashboard (Vitest + tsc)
./scripts/test-workers.sh                                # workers Python, em PostgreSQL descartável
cd frontend && npm run dev                               # dev server em http://127.0.0.1:5173, proxy de /api para :3000
```

`VITE_API_TARGET` e `VITE_HOST` ajustam o proxy e o endereço do dev server.

## Instalador para Windows (protótipo)

Em [launcher/](launcher/) há um launcher (Python e WPF/.NET) que gera senhas, sobe a stack, faz backup e verifica atualizações para quem prefere um aplicativo a linhas de comando. É um protótipo e **não é necessário** para rodar o projeto; veja [launcher/docs/INSTALACAO.md](launcher/docs/INSTALACAO.md).

## Segurança

- O `.env` fica só na sua máquina e está no `.gitignore`. Não o publique.
- Nenhuma porta do banco, da API interna ou dos workers é publicada.
- O pipeline principal não usa LLM nem APIs pagas. A única chamada externa é o download público dos resultados no portal da Caixa.

## Estrutura

```
backend/    API Fastify (TypeScript)
frontend/   Dashboard React + Nginx
workers/    coletor, analisador, estatísticas, simulações e backtests (Python)
infra/      init e migrations do PostgreSQL, Portainer, utilitários
scripts/    start (sh/ps1), testes de workers, firewall LAN
launcher/   instalador/launcher para Windows (opcional)
docs/       contrato da API
```

## Licença

Apache License 2.0. Veja [LICENSE](LICENSE).

Os resultados são dados públicos da Caixa Econômica Federal; este projeto não é afiliado a ela.
