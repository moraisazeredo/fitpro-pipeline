-- Check-ins com a regra da validação 2 aplicada (Etapa 8.4: sinalizar, não apagar).
--
-- Decisão: check-in sem hora_saida recebe uma duração padrão de var('duracao_padrao_min') minutos (70),
-- a mediana dos check-ins completos. Motivos:
--   * a falta de saída é aleatória (~3% em toda modalidade, unidade, período e mês);
--   * a duração é homogênea (mediana 70 min em todas as modalidades e períodos);
--   * excluir subestimaria a ocupação em ~3% em todas as horas, e esses alunos estiveram na academia.
-- Treinos que atravessam a meia-noite (saída < entrada) são válidos: a duração soma 24h.

with checkins as (

    select * from {{ ref('stg_checkins') }}

),

ajustados as (

    select
        *,
        hora_saida is null                                       as fl_sem_saida,
        coalesce(
            hora_saida,
            hora_entrada + interval '{{ var("duracao_padrao_min") }} minutes'
        )                                                        as hora_saida_ajustada
    from checkins

)

select
    id_checkin,
    id_aluno,
    id_unidade,
    data,
    hora_entrada,
    hora_saida,
    modalidade,
    fl_sem_saida,
    hora_saida_ajustada,
    hora_saida_ajustada < hora_entrada                           as fl_virada_meia_noite,
    (
        extract(epoch from
            case
                when hora_saida_ajustada >= hora_entrada then hora_saida_ajustada - hora_entrada
                else hora_saida_ajustada - hora_entrada + interval '24 hours'
            end
        ) / 60
    )::integer                                                   as duracao_minutos,
    case
        when fl_sem_saida then 'imputada (mediana {{ var("duracao_padrao_min") }} min)'
        else 'registrada'
    end                                                          as origem_duracao
from ajustados
