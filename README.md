# Simulador PPGE

Simulador de credenciamento docente do PPGE (IMECC · Unicamp). O docente envia
o currículo Lattes e as licenças, e o app diz se a produção atinge o mínimo
para o credenciamento, usando o SJR (SCImago Journal Rank) das revistas.

**Acesse o app:** <https://62g6vb-isabela0diniz0cia.shinyapps.io/simulador-ppge/>
(entra quem tem e-mail institucional da Unicamp)

Feito em R (Shiny) com um banco SQLite. As contas são feitas em SQL.

## Autoras

- Isabela Diniz Cia (RA 280902)
- Luiza Tortorelli (RA 273816)
- Melissa Schiavon Pastene (RA 270324)
- Sarah Mariuci (RA 244678)

## Regras

1. **Nota do artigo:** é o maior percentil da revista entre 2022 e 2025 no SCImago.
   O percentil é a parte das revistas da mesma área com SJR menor ou igual ao da
   revista (1 é a melhor). Se a revista está em mais de uma área, vale o maior.
   A nota é a mesma mesmo quando o período aumenta com as licenças.
2. **Período:** são 4 anos, de 01/01/2022 a 31/12/2025 (os anos do banco). Ele
   aumenta com as licenças (Artigo Y do case), que somam entre si:
   - **Licença médica:** o início volta o número de dias da licença (dia repetido
     conta uma vez).
   - **Licença parental:** cada licença soma 2 anos (até 3 licenças).
   - **PcD** (docente, ou cônjuge ou dependente com deficiência ou que precisa de
     cuidados especiais contínuos): soma 2 anos. O case fala em "50%" e em "até
     cinco anos"; adotamos os 50% (+2 anos).
3. **Não pontuam:** nota abaixo de 0,25, revista fora do SCImago e artigo sem ISSN.
4. **Mínimo:** a soma dos 4 melhores artigos precisa ser 1,25 ou mais.

## O app

| Aba               | O que faz                                                      |
|-------------------|----------------------------------------------------------------|
| Início            | Passo a passo, regras e dúvidas frequentes                     |
| Calcular          | Envia o currículo, informa licenças e baixa o relatório em PDF |
| Simulação         | Testa quanto a nota sobe com um artigo novo numa revista       |
| Explorar revistas | Ranking e gráfico do percentil das revistas de uma área        |
| Como baixar       | Como baixar o currículo em HTML ou XML (com imagens)           |

**Acesso:** a pessoa digita o e-mail institucional. Se ele terminar com
`@unicamp.br`, `@dac.unicamp.br` ou `@ime.unicamp.br`, o app mostra a senha e
libera a entrada.

**Currículo:** o app aceita dois formatos.

- **HTML**: a página pública do currículo na busca do Lattes
  (<https://busca-cv-lattes.cnpq.br/busca>). Só traz o ISSN das revistas com JCR,
  então um artigo numa revista sem JCR não pontua pelo HTML, mesmo que a revista
  esteja no SCImago.
- **XML ou ZIP**: o próprio docente baixa na Plataforma Lattes. Traz o ISSN de
  todos os artigos.

**Relatório em PDF:** depois do cálculo, o botão **Baixar relatório** (logo abaixo
do resultado) gera um PDF com as logos da Unicamp e do IMECC, com:

- nome do docente, período de avaliação (já com as licenças), pontuação e
  resultado (atinge ou não o mínimo);
- as licenças médicas informadas (só aparece se houver);
- os 4 melhores artigos e todos os artigos do período, com a nota e a situação
  de cada um;
- as regras usadas no cálculo.

Enquanto o PDF é gerado, o app mostra "Gerando o relatório..." e o botão fica
desativado, para não baixar mais de uma vez.

## Arquivos

| Arquivo          | O que faz                                                                    |
|------------------|------------------------------------------------------------------------------|
| `criar_banco.R`  | **Passo 1.** Lê as planilhas do SCImago, calcula os percentis e monta o banco |
| `funcoes.R`      | Lê o currículo (XML, ZIP ou HTML) e calcula a nota de cada artigo            |
| `app.R`          | **Passo 2.** O app: telas, login e contas                                    |
| `relatorio.Rmd`  | Modelo do relatório em PDF                                                   |
| `publicar.R`     | **Passo 3.** Publica o app no shinyapps.io                                   |
| `dados/brutos/`  | Planilhas do SCImago (2022 a 2025)                                           |
| `logos/`         | Logos da Unicamp e do IMECC                                                  |
| `imagens/`       | Prints do passo a passo da aba Como baixar                                   |

O banco (`dados/simulador.sqlite`) tem três tabelas:

| Tabela      | O que tem                                   |
|-------------|---------------------------------------------|
| `percentis` | Revista, ano, área, SJR e percentil na área |
| `revistas`  | Nome da revista e a nota (maior percentil)  |
| `issn`      | ISSN de cada revista                        |

Os dados do docente ficam em tabelas temporárias, que somem quando o app fecha.

## Como rodar no computador

1. Instale os pacotes (uma vez):

   ```r
   install.packages(c("shiny", "bslib", "DBI", "RSQLite", "xml2", "ggplot2",
                      "rmarkdown", "knitr", "rsconnect", "tinytex"))
   tinytex::install_tinytex()  # para gerar o PDF
   ```

2. Rode o `criar_banco.R` (menos de 1 minuto). O banco não vai para o GitHub.
3. Crie o arquivo `.Renviron` na pasta do projeto com a linha
   `SIMULADOR_SENHA=a_senha_escolhida`. Ele também não vai para o GitHub.
4. Abra o `app.R` e clique em **Run App**. Para parar, clique em **Stop**.

## Ano novo do SCImago

1. Coloque o CSV novo em `dados/brutos/` (ex.: `scimagojr 2026.csv`).
2. No topo do `criar_banco.R`, mude a linha `anos <- 2022:2025`.
3. Rode o `criar_banco.R`. O período e as colunas do app mudam sozinhos.

## Publicar no shinyapps.io

1. Só na primeira vez: crie a conta em <https://www.shinyapps.io>, vá em
   **Account > Tokens > Show secret** e rode no console o comando
   `rsconnect::setAccountInfo(...)`. Não cole esse comando em nenhum arquivo.
2. Com o app parado, rode `source("publicar.R")`.

O site **não atualiza sozinho**: depois de cada mudança, rode o `publicar.R`
de novo. O link continua o mesmo.

## Privacidade

- O currículo é usado só enquanto o app está aberto e depois é apagado.
- O PDF é gerado só no download e não fica guardado.
- A senha fica no `.Renviron`, fora do GitHub.
