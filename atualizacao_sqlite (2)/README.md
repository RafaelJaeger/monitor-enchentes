# Monitor de Enchentes (Opção 3, Flutter)

ATENÇÃO: esta versão deve ser validada no GitHub Actions e no celular.

## Como rodar localmente
flutter create --platforms=android --project-name monitor_enchentes --org br.com.exemplo .
python3 tool/config_android.py   (uma única vez)
flutter pub get && flutter test && flutter run

## Dados reais
Sem configuração, o app abre em modo demonstração (dados fictícios).
Abra https://sistemas.defesacivil.rs.gov.br/api-redehidrometeorologica e cole o texto EXATO
das consultas em assets/tags_data.graphql e assets/historic.graphql, substituindo todo o conteúdo.
Depois, pare o app e execute `flutter run` novamente.
A estrutura das respostas foi obtida de um resumo do guia; confira com dados reais.
Limite: 120 requisições por minuto por IP.

## Telas, requisitos e permissões
Ver DOCUMENTACAO.md. A compilação é feita pelo GitHub Actions (.github/workflows/apk.yml), que executa tool/config_android.py.
