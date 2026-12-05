# Relatório de qualidade de dados (R2)

Gerado em 05/12/2026 por `docs/gerar_relatorio_qualidade.py` a partir do schema `public_dq` (modelos `models/quality/`). Quantidade zero também aparece.

## Validação 4: unicidade das chaves primárias

| tabela | chave | qtd_linhas | qtd_distintos | qtd_nulos | qtd_repetidos |
|---|---|---|---|---|---|
| stg_aluno | id_aluno | 12000 | 12000 | 0 | 0 |
| stg_calendario | data | 365 | 365 | 0 | 0 |
| stg_checkins | id_checkin | 548273 | 548273 | 0 | 0 |
| stg_pagamentos | id_pagamento | 102352 | 102352 | 0 | 0 |
| stg_plano | id_plano | 5 | 5 | 0 | 0 |
| stg_unidade | id_unidade | 12 | 12 | 0 | 0 |

Chaves repetidas listadas uma a uma ficam em `public_dq.dq_chaves_repetidas`.

## Validação 5: integridade referencial

| relacao | qtd_linhas | qtd_nulos | qtd_orfaos |
|---|---|---|---|
| stg_aluno.id_plano -> stg_plano.id_plano | 12000 | 0 | 0 |
| stg_aluno.id_unidade_origem -> stg_unidade.id_unidade | 12000 | 0 | 0 |
| stg_checkins.data -> stg_calendario.data | 548273 | 0 | 0 |
| stg_checkins.id_aluno -> stg_aluno.id_aluno | 548273 | 0 | 0 |
| stg_checkins.id_unidade -> stg_unidade.id_unidade | 548273 | 0 | 0 |
| stg_pagamentos.id_aluno -> stg_aluno.id_aluno | 102352 | 0 | 0 |

## Validações 2, 3, 6 e 7: coerência

| validacao | regra | tabela | qtd_violacoes | qtd_base | pct | acao_tomada |
|---|---|---|---|---|---|---|
| V2 | checkin sem hora_saida | stg_checkins | 16419 | 548273 | 2.99 | mantido e sinalizado (int_checkins.fl_sem_saida); duracao padrao de 70 min (mediana dos completos) usada na ocupacao |
| V2 | checkin que atravessa a meia-noite | stg_checkins | 1401 | 548273 | 0.26 | mantido; nao e erro: duracao calculada somando 24h (int_checkins.fl_virada_meia_noite) |
| V2 | checkin com duracao zero ou acima de 5h | stg_checkins | 0 | 548273 | 0.0 | reportado (teste assert_saida_depois_da_entrada, severidade warn) |
| V3 | aluno Ativo com data_cancelamento preenchida | stg_aluno | 0 | 12000 | 0.0 | reportado (teste assert_status_coerente_com_cancelamento, severidade warn) |
| V3 | aluno Cancelado sem data_cancelamento | stg_aluno | 0 | 12000 | 0.0 | reportado (teste assert_status_coerente_com_cancelamento, severidade warn) |
| V6 | checkin antes da data_matricula | stg_checkins | 0 | 548273 | 0.0 | reportado (teste assert_checkin_dentro_do_contrato, severidade warn); nao apagado |
| V6 | checkin depois da data_cancelamento | stg_checkins | 0 | 548273 | 0.0 | reportado (teste assert_checkin_dentro_do_contrato, severidade warn); nao apagado |
| V7 | status Pago/Pago em atraso sem data_pagamento | stg_pagamentos | 0 | 102352 | 0.0 | reportado (teste assert_pago_com_data_pagamento, severidade warn) |
| V7 | status Em aberto com data_pagamento preenchida | stg_pagamentos | 0 | 102352 | 0.0 | reportado (teste assert_pago_com_data_pagamento, severidade warn) |

## Reconciliação entre camadas

| tabela | linhas_raw | linhas_staging | linhas_intermediate | diferenca | status |
|---|---|---|---|---|---|
| dim_aluno | 12000 | 12000 |  | 0 | OK |
| dim_calendario | 365 | 365 |  | 0 | OK |
| dim_plano | 5 | 5 |  | 0 | OK |
| dim_unidade | 12 | 12 |  | 0 | OK |
| fato_checkins | 548273 | 548273 | 548273.0 | 0 | OK |
| fato_pagamentos | 102352 | 102352 |  | 0 | OK |
