-- Validações 2, 3, 6 e 7: regras de coerência.
-- Grão: 1 linha por regra. Quantidade zero também aparece.
-- qtd_base = total de linhas da tabela avaliada; pct = qtd_violacoes / qtd_base.
-- acao_tomada: o que o pipeline faz com as linhas afetadas (nada é apagado na staging).

with checkins as (
    select * from {{ ref('stg_checkins') }}
),

alunos as (
    select * from {{ ref('stg_aluno') }}
),

pagamentos as (
    select * from {{ ref('stg_pagamentos') }}
),

checkins_aluno as (
    select c.*, a.data_matricula, a.data_cancelamento
    from checkins c
    join alunos a on a.id_aluno = c.id_aluno
),

regras as (

    -- Validação 2: check-in sem hora de saída
    select
        1 as ordem,
        'V2'::text as validacao,
        'checkin sem hora_saida'::text as regra,
        'stg_checkins'::text as tabela,
        count(*) filter (where hora_saida is null) as qtd_violacoes,
        count(*) as qtd_base,
        'mantido e sinalizado (int_checkins.fl_sem_saida); duracao padrao de {{ var("duracao_padrao_min") }} min (mediana dos completos) usada na ocupacao'::text as acao_tomada
    from checkins

    union all

    -- Validação 2 (complemento): treino que atravessa a meia-noite (saída < entrada)
    select
        2, 'V2', 'checkin que atravessa a meia-noite', 'stg_checkins',
        count(*) filter (where hora_saida < hora_entrada),
        count(*),
        'mantido; nao e erro: duracao calculada somando 24h (int_checkins.fl_virada_meia_noite)'
    from checkins

    union all

    -- Validação 2 (complemento): duração impossível (zero ou acima de 5h, já considerando a meia-noite)
    select
        3, 'V2', 'checkin com duracao zero ou acima de 5h', 'stg_checkins',
        count(*) filter (
            where hora_saida is not null
              and (
                  case
                      when hora_saida >= hora_entrada then hora_saida - hora_entrada
                      else hora_saida - hora_entrada + interval '24 hours'
                  end <= interval '0 minutes'
                  or
                  case
                      when hora_saida >= hora_entrada then hora_saida - hora_entrada
                      else hora_saida - hora_entrada + interval '24 hours'
                  end > interval '5 hours'
              )
        ),
        count(*),
        'reportado (teste assert_saida_depois_da_entrada, severidade warn)'
    from checkins

    union all

    -- Validação 3: status coerente com data_cancelamento
    select
        4, 'V3', 'aluno Ativo com data_cancelamento preenchida', 'stg_aluno',
        count(*) filter (where status = 'Ativo' and data_cancelamento is not null),
        count(*),
        'reportado (teste assert_status_coerente_com_cancelamento, severidade warn)'
    from alunos

    union all

    select
        5, 'V3', 'aluno Cancelado sem data_cancelamento', 'stg_aluno',
        count(*) filter (where status = 'Cancelado' and data_cancelamento is null),
        count(*),
        'reportado (teste assert_status_coerente_com_cancelamento, severidade warn)'
    from alunos

    union all

    -- Validação 6: coerência temporal do check-in
    select
        6, 'V6', 'checkin antes da data_matricula', 'stg_checkins',
        count(*) filter (where data < data_matricula),
        (select count(*) from checkins),
        'reportado (teste assert_checkin_dentro_do_contrato, severidade warn); nao apagado'
    from checkins_aluno

    union all

    select
        7, 'V6', 'checkin depois da data_cancelamento', 'stg_checkins',
        count(*) filter (where data > data_cancelamento),
        (select count(*) from checkins),
        'reportado (teste assert_checkin_dentro_do_contrato, severidade warn); nao apagado'
    from checkins_aluno

    union all

    -- Validação 7: coerência do pagamento
    select
        8, 'V7', 'status Pago/Pago em atraso sem data_pagamento', 'stg_pagamentos',
        count(*) filter (where status_pagamento in ('Pago', 'Pago em atraso') and data_pagamento is null),
        count(*),
        'reportado (teste assert_pago_com_data_pagamento, severidade warn)'
    from pagamentos

    union all

    select
        9, 'V7', 'status Em aberto com data_pagamento preenchida', 'stg_pagamentos',
        count(*) filter (where status_pagamento = 'Em aberto' and data_pagamento is not null),
        count(*),
        'reportado (teste assert_pago_com_data_pagamento, severidade warn)'
    from pagamentos

)

select
    ordem,
    validacao,
    regra,
    tabela,
    qtd_violacoes,
    qtd_base,
    round(100.0 * qtd_violacoes / nullif(qtd_base, 0), 2) as pct,
    acao_tomada
from regras
order by ordem
