-- The source has several rows for some accidents (one per road at an intersection).
-- The silver layer keeps one row per accident: the most important road (lowest catr), then the highest speed limit.
with source as (
    select * from {{ source('bronze', 'lieux') }}
),

typed as (
    select
        trim("Num_Acc") as num_acc,
        {{ clean_int('catr') }} as categorie_route,
        {{ clean_int('circ') }} as regime_circulation,
        {{ clean_int('nbv') }} as nb_voies,
        {{ clean_int('prof') }} as profil,
        {{ clean_int('plan') }} as trace_plan,
        {{ clean_int('surf') }} as etat_surface,
        {{ clean_int('infra') }} as infrastructure,
        {{ clean_int('situ') }} as situation,
        -- Speed limits above 130 km/h or below 5 km/h are entry errors
        case
            when {{ clean_int('vma') }} between 5 and 130 then {{ clean_int('vma') }}
        end as vitesse_max
    from source
)

select *
from typed
qualify row_number() over (
    partition by num_acc
    order by categorie_route nulls last, vitesse_max desc nulls last
) = 1
