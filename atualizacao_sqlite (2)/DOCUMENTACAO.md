# Documentação: Monitor de Enchentes

## Telas e fluxos
- Resumo: contagem por estado e estações favoritas -> Detalhe.
- Estações: busca e filtros (município, região, tipo), favoritas -> Detalhe.
- Mapa: marcadores (mesmos filtros) -> Detalhe.
- Sobre: fontes, limites, aviso e notificação de teste.
- Detalhe: medições, limiares, risco, gráficos (24 h, 7, 30, 89 dias ou personalizado).

## Armazenamento local
SQLite (sqflite), banco monitor.db, tabela cache(chave, conteudo, salvo_em): última lista de
estações e históricos consultados no modo real. Usado quando a consulta falha, com aviso na tela.
Dados sem criptografia própria e sem limpeza automática. Favoritas ficam no shared_preferences.
Com o app em execução, há atualização a cada 5 minutos (o Android pode suspendê-la em segundo plano).

## Endpoint
POST https://redehidrometeorologica.defesacivil.rs.gov.br/graphql (tags_data e historic).
Mapa: https://tile.openstreetmap.org. Sem token descrito no guia; sem login/JWT.

## Permissões
INTERNET e POST_NOTIFICATIONS (solicitada ao usuário).

## Contrato proposto para o backend (opcional, por estação)
limiares: {atencao, alerta, criticidade} em metros; risco_alagamento: {indicacao}; position.municipio.
Não constam do resumo do guia. Com a consulta atual, podem não ser enviados.

## Situação dos requisitos
| Código | Situação no código |
|---|---|
| HM-01 a HM-04 | Implementados; validar no celular |
| HM-05 | Implementado; município só aparece se a fonte informar |
| HM-06 | Tela pronta; na demonstração, valores fictícios; depende do serviço |
| HM-07 | Notificação local ao consultar e botão de teste; sem disparo externo nem envio com app fechado |
| HM-08 | Tela pronta; na demonstração, exemplo fictício; depende do backend |
| HM-09 | Implementado |
| HM-10 | Implementado; texto pendente de validação técnica |

## Pendências dos entregáveis
Testes cobrem só dados, formato de data e resposta inválida (sem navegação, autenticação,
integração real ou compatibilidade). Versão mínima do Android a definir (padrão do Flutter).
AAB assinado com chave de teste: não serve para publicação. Homologação não realizada.
