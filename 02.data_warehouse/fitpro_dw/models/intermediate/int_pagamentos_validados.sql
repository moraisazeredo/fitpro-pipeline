-- 1 linha por pagamento: unidade de origem do aluno + flags de emissão, recebimento e validação 7.
-- Regra do slide: a unidade da receita é a id_unidade_origem do aluno (não a unidade do check-in).

with pagamentos as (
    select * from {{ ref('stg_pagamentos') }}
),

alunos as (
    select id_aluno, id_unidade_origem, id_plano
    from {{ ref('stg_aluno') }}
)

select
    p.id_pagamento,
    p.id_aluno,
    a.id_unidade_origem,
    a.id_plano,
    p.competencia,
    p.competencia_inicio,
    p.data_vencimento,
    p.data_pagamento,
    p.valor,
    p.status_pagamento,
    p.metodo,
    p.status_pagamento <> 'Estornado'                                   as fl_emitida,
    p.status_pagamento in ('Pago', 'Pago em atraso')                    as fl_recebida,
    p.status_pagamento = 'Em aberto'                                    as fl_em_aberto,
    (p.status_pagamento in ('Pago', 'Pago em atraso') and p.data_pagamento is null)
        or (p.status_pagamento = 'Em aberto' and p.data_pagamento is not null) as fl_incoerente_v7
from pagamentos p
left join alunos a
    on a.id_aluno = p.id_aluno
