{{ config(tags=['role3']) }}
select account_id,count(*) as n_loans from {{ ref('stg_loan') }}
group by account_id having count(*)>1
