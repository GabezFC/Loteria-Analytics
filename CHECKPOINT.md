# CHECKPOINT — Loteria Analytics (série de prompts 01–10)

## Etapa 01 — Auditoria e baseline
- **Data:** 2026-12-10. **Commit/versão base:** `98ce0ab` (branch `Melhoria`); alterações desta etapa não commitadas.
- **Status:** concluída (gate atendido). Nenhuma lógica alterada.
- **Arquivos:** `workers/probabilities_test.py` (novo, oráculo hipergeométrico), `CHECKPOINT.md` (novo). `backend.zip` não rastreado, preexistente, ignorado.
- **Testes (reais):**
  - Workers (`bash scripts/test-workers.sh`, PostgreSQL descartável): 73 OK.
  - Backend (`npm test`): 63 OK. Frontend (`npm test`): 49 OK.
  - Oráculo novo (`python -m unittest probabilities_test`): 6 OK — normalização da PMF, média K·B/N (=9 na Lotofácil), C(25,15)=3.268.760, jackpot 1/3.268.760, m bilhetes distintos = m/3.268.760, conferência com enumeração bruta (N=10,K=4,B=5), ROI exemplo (custo 40, prêmio 42 → líquido 2, ROI 5%).
- **Inventário (resumo, evidência por arquivo):**
  - Migrations 002–006: `lottery_draw`, `draw_number`, `draw_prize_tier`, `ingest_*`, `job`, `collector_status`, `probability_table`, `analysis_*`, `number_stat`, `combination_stat`, `experiment`, `experiment_result`, `suggestion_set`, `suggestion`.
  - API (Fastify): `/api/health`, lotteries, draws, ingestion, jobs, probabilities, stats, `/api/models`, `/api/experiments`, `/api/suggestions`.
  - Workers: `probabilities.py` (Fraction exato, `hypergeom-exact-v1`), `stats.py`, `backtest.py` (MODEL_CATALOG, MIN_HISTORY=120, Gumbel-top-k), `simulate.py`, `suggestions.py` (4 estratégias), `experiment_jobs.py`, `ingest.py`, `coletor.py`, `analisador.py`.
- **Requisitos (existente/parcial/ausente):**
  - Probabilidades exatas, estatística, backtest walk-forward, Monte Carlo, sugestões, ingestão idempotente: **existentes**.
  - Conferência automática de bilhetes vs concurso-alvo (estados, ROI, faixa, rateio): **ausente** (nenhum `ROI`/conferência em workers/backend).
  - Registro imutável de bilhetes com origem/orçamento/regra de premiação/concurso-alvo: **parcial** (`suggestion_set`/`suggestion` existem; campos a revisar na 02).
  - `sample_tickets` não deduplica bilhetes entre si (parcial; tratar na 03). Catálogos `MODELS`/`STRATEGIES` duplicados entre `backend/src/experiments.ts` e workers (divergência potencial; tratar na 03).
- **Decisões:** manter hipóteses do ZIP validadas apenas onde verificadas acima; não reimplementar o existente.
- **Bloqueios:** nenhum.
- **Próximo passo:** Etapa 02 — migration 007 (estados de conferência, valores decimais, custo vigente, chave única bilhete/concurso/versão), job idempotente de conferência integrado ao coletor, endpoints de histórico.
