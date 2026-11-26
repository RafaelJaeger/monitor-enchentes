# Monitor de Enchentes (Opção 3, Flutter)

ATENÇÃO: este código ainda não foi compilado nem testado. Rode antes da apresentação.

## Como rodar
1. Extraia o zip, entre na pasta e execute:
   flutter create --platforms=android --project-name monitor_enchentes --org br.com.exemplo .
   flutter pub get
   flutter test
   flutter run            (celular Android com depuração USB, ou emulador)
2. APK de teste: flutter build apk --debug
   Arquivo: build/app/outputs/flutter-apk/app-debug.apk
3. Para APK release, adicione em android/app/src/main/AndroidManifest.xml, antes de <application>:
   <uses-permission android:name="android.permission.INTERNET"/>
Se o flutter create gerar test/widget_test.dart, apague esse arquivo.

## Dados reais
Sem configuração, o app abre em modo demonstração (dados fictícios).
Abra https://sistemas.defesacivil.rs.gov.br/api-redehidrometeorologica e cole o texto EXATO
das consultas em assets/tags_data.graphql e assets/historic.graphql, substituindo todo o conteúdo.
Depois, pare o app e execute `flutter run` novamente.
A estrutura das respostas foi obtida de um resumo do guia; confira com dados reais.
Limite: 120 requisições por minuto por IP.

## Requisitos
| Código | Situação no código |
|---|---|
| HM-01 | Resumo por estado e favoritas |
| HM-02 | Lista e mapa |
| HM-03 | Detalhes (variáveis com valor) |
| HM-04 | Gráficos: nível, chuva e temperatura |
| HM-05 | Região (a fonte não tem campo de município), tipo, período, busca, favoritas |
| HM-06 | Parcial: categorias sim; valores dos limiares não vêm nas consultas |
| HM-07 | Pendente: há só aviso dentro do app ao atualizar, sem notificação do Android |
| HM-08 | Pendente: depende de backend; o app informa "indisponível" |
| HM-09 | Data/hora, dados atrasados e erros |
| HM-10 | Aba Sobre (texto a validar pelo responsável técnico) |

## Telas e permissões
Resumo, Estações, Mapa, Sobre e Detalhe. Endpoint:
https://redehidrometeorologica.defesacivil.rs.gov.br/graphql (consultas tags_data e historic).
Permissão: INTERNET. O guia não descreve token, por isso não há login/JWT.
O mapa usa tiles do OpenStreetMap (precisa de internet).
