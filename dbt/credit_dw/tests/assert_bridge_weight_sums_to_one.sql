{{ config(tags=['role3']) }}
select account_sk from {{ ref('bridge_account_client') }}
group by account_sk
having abs(sum(weight)-1)>0.000001 or count(*) filter(where is_owner)<>1
