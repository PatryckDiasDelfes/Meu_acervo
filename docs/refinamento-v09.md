# Exportação da conta e consulta Premium

Em Conta e privacidade, **Exportar dados da conta** baixa um ZIP com
`dados-da-conta.json` e as imagens WebP privadas em `capas/`. Cada imagem
usa o código da edição como nome. O histórico inclui os empréstimos em que
a conta participa, seu papel, o estado, o prazo e a última atualização.
Os identificadores da outra conta ficam fora do arquivo. O endpoint JSON
continua disponível e também inclui o histórico de empréstimos.

Em Administração Premium, informe o código e selecione **Consultar conta**.
A consulta mostra o acesso atual, a validade da concessão manual e o estado
e validade das assinaturas em teste e produção. A renovação cancelada pode
ter um período pago ainda válido. A conta deve ser consultada antes de
conceder ou revogar acesso manual, e o painel atualiza os detalhes após
a ação.
