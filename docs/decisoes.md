# Decisões e premissas

Registro de cada "Decisão sua" e pergunta-guia do projeto. Formato: contexto, opções, escolha e impacto.
Números medidos nos dados de 2025 (`fitpro_dw`).

---

## Camada de staging (Etapa 7)

### D1. Colunas S/N
- **Contexto:** `possui_piscina`, `acesso_todas_unidades`, `inclui_aulas_coletivas`, `fim_de_semana` e `feriado` chegam como texto `S`/`N`.
- **Opções:** (a) manter o texto S/N (b) converter para boolean.
- **Escolha:** (b) boolean, com `case upper(trim(x)) when 'S' then true when 'N' then false end`.
- **Por quê:** filtros ficam simples e sem ambiguidade de caixa ou espaço; qualquer valor fora de S/N vira nulo e é pego pelo teste `not_null`.
- **Impacto:** só a staging; os dados não tinham valores fora de S/N.

### D2. Competência (AAAA-MM)
- **Opções:** (a) manter só o texto (b) só data (c) as duas.
- **Escolha:** (c). `competencia` continua texto `AAAA-MM` (é o que o schema de saída pede) e `competencia_inicio` é a data do 1º dia do mês, para joins com datas.

### D3. Tipos e limpeza
- Datas como `date`, valores como `numeric(10,2)`, horas como `time`, chaves como `integer`, provados por **contratos do dbt** (`contract: enforced`) nos 6 modelos de staging.
- Texto vazio vira nulo (`nullif(trim(x), '')`). Nenhuma linha é removida na staging (`equal_rowcount` raw = staging nas 6 tabelas).
- A Etapa 5 não mostrou problemas de formato: todas as datas são `AAAA-MM-DD`, todas as horas `HH:MM`, sem espaços sobrando. Por isso não houve padronização de acentos ou caixa além do `trim`.

### D4. Nomes dos schemas
- **Escolha:** sem a macro `generate_schema_name`; os schemas ficam com o prefixo do target: `public_staging`, `public_intermediate`, `public_dq`, `public_consumo`.
- **Impacto:** nenhum na lógica; consultas, export e painel usam os nomes com prefixo.

### D5. Materialização
- staging = **view** (leve, sempre reflete a raw); intermediate, dq e consumo = **table** (são lidas várias vezes: pelos testes, pelo export e pelo painel).

---

## Qualidade de dados (Etapa 8)

### D6. Severidade dos testes
- **error** (para o pipeline): PK (`unique` + `not_null`), domínio (`accepted_values`), faixas (`accepted_range`), contratos, grão das tabelas de consumo e reconciliações de receita, cancelamentos e ocupação. Uma PK duplicada quebra todos os joins; um indicador que não reconcilia não pode ir para o painel.
- **warn** (só reporta): integridade referencial (FK) e coerências das validações 3, 6 e 7, porque o slide pede "validar e reportar; não apagar sem registrar". As quantidades ficam no relatório `dq_*`.

### D7. Validação 2: check-in sem hora de saída
- **Contexto:** 16.419 check-ins (2,99%) sem `hora_saida`.
- **Análise:** a ausência é aleatória: ~3% em todas as modalidades (2,83% a 3,02%), unidades (2,87% a 3,13%), períodos do dia e meses. A duração dos 531.854 check-ins completos é homogênea: mediana de **70 min** em todas as modalidades e períodos (p25 = 56, p75 = 83).
- **Opções:** (a) excluir da ocupação (b) assumir uma duração padrão.
- **Escolha:** (b) 70 min (`var('duracao_padrao_min')` no `dbt_project.yml`). A linha é mantida e sinalizada (`int_checkins.fl_sem_saida`, `origem_duracao`).
- **Por quê:** excluir subestimaria a ocupação em ~3% em todas as horas, e esses alunos estiveram na academia. Como a mediana é igual em todos os recortes, um valor único é o mais simples de explicar.
- **Impacto:** afeta apenas `cons_ocupacao`.

### D8. Treinos que atravessam a meia-noite
- **Contexto:** 1.401 check-ins com saída menor que a entrada (ex.: 22:48 a 00:23).
- **Escolha:** não são erro. A duração soma 24h e, na ocupação, a parte depois da meia-noite cai no dia seguinte. Só seria erro uma duração zero ou acima de 5h (0 casos; a maior é 2h49).

### D9. Validações 3, 6 e 7
- 0 casos em cada uma (status x data_cancelamento, check-in fora do contrato, pagamento incoerente). Ficam como testes `warn` e linhas do `dq_coerencia`, prontos para reportar se aparecerem em um extrato futuro.

---

## Regras de negócio (Etapa 9)

### D10. Aluno ativo em uma data D (9.1)
- **Regra:** `data_matricula <= D` e (`data_cancelamento` nula ou `data_cancelamento >= D`). Implementada uma vez na macro `macros/aluno_ativo_em.sql` e reusada em R5, R6 e R8.
- **Dia do cancelamento:** conta como último dia de contrato. Assim, quem cancela no dia 1 do mês (38 casos em 2025) é ativo no dia 1 e o numerador do churn fica contido no denominador.
- **Status x datas:** tudo é derivado das datas. `status` é uma foto atual e não responde "ativo em qualquer dia". Os dois nunca discordam nos dados (0 casos).

### D11. Receita e inadimplência (R3 + R4)
- **Unidade:** `id_unidade_origem` do aluno (regra do slide), via join pagamento → aluno.
- **Receita pela competência** (mês de referência da mensalidade), não pela `data_pagamento`: o grão do slide é competência × unidade e assim a receita de um mês não muda quando um atraso é pago depois.
- **Emitidas:** mensalidades sem `Estornado` (1.030 estornos ficam fora).
- **Inadimplência:** quantidade Em aberto ÷ quantidade emitida (% de mensalidades, não de valor).
- **144 linhas:** `cross join` meses × unidades + `left join` + `coalesce(…, 0)`; divisão protegida com `nullif`; arredondamento para `numeric(12,2)` e `numeric(5,2)`.

### D12. Churn (R6)
- **ativos_inicio_mes:** regra D10 aplicada ao dia 1.
- **cancelamentos:** `data_cancelamento` dentro do mês.
- **Matrícula e cancelamento no mesmo mês:** entraria em `cancelamentos` daquele mês, mas não em `ativos_inicio_mes` (matriculou depois do dia 1). Nos dados há 0 casos.
- **Plano:** o `id_plano` da `dim_aluno` é o plano atual. **Premissa: não houve troca de plano em 2025.**
- **Churn médio do painel:** média simples dos 12 meses do churn da rede (cancelamentos ÷ ativos do dia 1, somando os planos). Média simples = 1,02%; a ponderada pelos ativos também dá 1,02% (meses entre 0,91% e 1,21%), então a escolha não muda o número.

### D13. Frequência (R5)
- **Quais check-ins:** todos os do mês dos alunos do plano. Nenhum check-in falhou na validação 6 (0 fora do contrato), então não há o que excluir.
- **Denominador:** alunos ativos em **algum dia do mês** (`ativos_no_mes`), não só os do dia 1. Quem se matricula no meio do mês treina e precisa estar no denominador; usar só os ativos do dia 1 inflaria a frequência. Esse número é igual à quantidade de mensalidades emitidas no mês, o que confirma a regra.
- **Resultado:** média de 5,36 check-ins por aluno por mês (4,88 a 5,62).

### D14. Inadimplência média do painel
- Média simples dos 12 meses (6,15%). A ponderada pelas emitidas dá 6,14%.

### D15. Ocupação (R7)
- **Alunos dentro na hora:** cada check-in conta na hora H proporcionalmente aos minutos que passou nela (`minutos_na_hora ÷ 60`). Ex.: 05:03 a 06:24 vale 0,95 aluno na hora 5 e 0,40 na hora 6. A soma é exatamente a média de alunos simultâneos na hora. Contar 1 em cada hora tocada superestimaria a ocupação.
- **Média dos dias:** denominador = número de vezes que aquele dia da semana ocorreu em 2025 (52 ou 53), contando dias sem movimento. Dividir só pelos dias com check-in superestimaria a ocupação.
- **Feriados:** entram. São dias de funcionamento normal (25.826 check-ins em feriados).
- **Check-in sem saída:** D7. **Virada da meia-noite:** D8. Minutos de 01/01/2026 são descartados (período = 2025).
- **Horas sem movimento:** aparecem com 0 (2.016 linhas; 352 com zero, a academia abre às 5h e o último check-in é às 22:59). O mapa de calor precisa da grade completa.
- **Ordem:** `dia_semana_num` (1 = Segunda … 7 = Domingo) só para ordenar.
- **Resultado:** ocupação máxima de 13,5% da capacidade (unidade 6, sexta às 19h); pico da rede de 7,6% (sábado às 19h). Nenhuma hora passa de 100%. A capacidade simultânea declarada é muito maior que o movimento real.

### D16. Alunos em risco (R8)
- **Ativo em 31/12/2025:** regra D10 com `var('data_referencia')`, nunca `current_date` (resultado reproduzível).
- **Limite:** entra quem tem `dias_sem_treino > 21`. Exatamente 21 dias **não** entra.
- **Nunca treinou:** `ultimo_checkin` nulo entra na lista (`dias_sem_treino` também nulo). São 37 alunos.
- **Plano e unidade:** nomes do plano atual e da unidade de origem.
- **Resultado:** 1.114 alunos (430 entre 22 e 30 dias, 647 há mais de 30 dias, 37 que nunca treinaram).

---

## Orquestração (Etapa 11)

### D17. Agendamento
- **Escolha:** `schedule=None` (manual). Os dados são um extrato estático de 2025; rodar `@daily` só repetiria o mesmo resultado. Com um extrato novo por dia, bastaria trocar para `@daily`.

### D18. Retries
- `validar_arquivos`: 0 (arquivo faltando não se resolve sozinho).
- `carregar_raw` e `exportar_consumo`: 2, com 30 s de intervalo (falhas de conexão com o banco costumam ser transitórias).
- Tasks do dbt: 0 (um teste reprovado dá o mesmo resultado se repetido).

### D19. Teste com severidade error para o export?
- **Sim.** Com o Cosmos, cada teste vira uma task; se um teste `error` falha, as tasks seguintes e o `exportar_consumo` não rodam, então nenhum CSV é gerado a partir de dados reprovados. Testes `warn` só reportam.

### D20. Idempotência da carga
- `TRUNCATE` + `COPY` de cada tabela numa única transação: rodar duas vezes dá as mesmas contagens, e uma falha no meio desfaz a carga inteira.

---

## Stack (critério "por que esta stack para este volume")

| Peça | Por quê |
|---|---|
| PostgreSQL 17 (Docker) | ~660 mil linhas cabem com folga num Postgres local; SQL padrão, `COPY` rápido, roda igual na máquina e no CI. Um warehouse em nuvem seria custo e complexidade sem ganho. |
| dbt | Transformações em SQL versionado, testes e contratos declarativos, linhagem e documentação automáticas. |
| Airflow (Astro CLI) + Cosmos | Orquestra carga → dbt → export com retries e logs; o Cosmos vira cada modelo e teste numa task visível. |
| Docker | Ambiente reproduzível do zero (banco e Airflow) com um comando. |
| uv | Ambiente Python fixo (3.12, `uv.lock`), sem depender do Python global. |
| Streamlit | Painel em código versionado, sobe com um comando e lê só a camada de consumo. |
