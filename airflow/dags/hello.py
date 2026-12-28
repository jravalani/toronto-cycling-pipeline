from airflow.sdk import DAG
from airflow.providers.standard.operators.bash import BashOperator

with DAG(dag_id="hello", schedule=None):
    one = BashOperator(task_id="one", bash_command="echo step one")
    two = BashOperator(task_id="two", bash_command="echo step two")

    one >> two