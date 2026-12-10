# Varreduras de tempo — E1, E2, E3

Estas três varreduras respondem à pergunta do Revisor 2 sobre a análise de
complexidade: como o tempo de execução cresce com o tamanho da população e com
a dimensão. **Rode as três na mesma máquina**, para os tempos terem todos a
mesma procedência. Os tempos do artigo revisado foram medidos em instâncias
Google Colab Pro+ (Intel Xeon @ 2.20 GHz, 2 vCPUs, Linux, R 4.6.2); o notebook
`colab/AGD_PSO_revision.ipynb` roda as mesmas varreduras lá.

As demais varreduras (E0 e da E5 em diante) não fazem parte deste roteiro.

## Como rodar, no RStudio

Descompacte a pasta em qualquer lugar. Na raiz há três arquivos:

```
RODAR_E1.R
RODAR_E2.R
RODAR_E3.R
```

Abra `RODAR_E1.R` no RStudio e clique em **Source** (ou `Ctrl+Shift+S`). O
script descobre sozinho a pasta do projeto, não é preciso ajustar caminho. O
progresso aparece no console, com ETA desde o primeiro minuto.

Se der erro dizendo que não encontrou o `config.R`, use
**Session → Set Working Directory → To Source File Location** e rode de novo.

Quem preferir linha de comando pode usar, da pasta do projeto:

```
Rscript experiments\run_sweep.R E1 --runs 5 --out results\timing\E1
```

Requisitos: R (o artigo revisado usou o R 4.6.2). O código usa apenas base R,
não há pacote a instalar.

## Três cuidados, porque o que se mede aqui é tempo

1. **Uma varredura por sessão.** Rode a E1, confira o resultado, só então a E2.
   Não encadeie as três.
2. **Nada mais rodando na máquina.** Feche navegador, Teams, OneDrive,
   atualizações. O antivírus varrendo o disco no meio da corrida aparece como
   drift.
3. **Plano de energia em Alto desempenho**, em Configurações → Sistema →
   Energia. No plano Equilibrado o Windows reduz o clock da CPU sozinho, e aí
   os tempos medidos não valem nada.

Cada varredura mede a si mesma: roda uma configuração idêntica no começo, no
meio e no fim, e compara. Se a diferença passar de 10%, imprime

```
WARNING: the environment moved by more than 10%.
```

Se isso aparecer, **os tempos daquela varredura não servem**. Vale descobrir o
que estava rodando junto e repetir. É por isso que se faz uma de cada vez.

## O que cada uma faz

- **E1** — população de 25 a 400 com o orçamento de avaliações fixo em 100.000,
  nos três benchmarks e nos três algoritmos. É a principal: o Corolário prevê
  que a razão AGD-PSO/GA cresça linearmente com N.
- **E2** — população de 25 a 400 com o número de gerações fixo em 999, só em
  G06. Aqui o termo quadrático do Teorema aparece sem o cancelamento que o
  orçamento fixo produz. **É a mais cara das três**: em N=400 o orçamento vira
  400.000 avaliações.
- **E3** — dimensão de 5 a 60 em G02, que mantém M=2 e a mesma estrutura de
  objetivo enquanto D cresce, de modo que D não fica confundido com o custo da
  função nem com o número de restrições.

As três estão em `--runs 5`. Para medir tempo isso basta, a variância de
relógio é baixa, e serve de sonda: se a máquina acusar drift logo na primeira,
melhor descobrir em meia hora do que em três.

## Se cair ou for interrompida

Rodar de novo retoma de onde parou: cada job é identificado pela coluna
`JobKey`, e o seed é o próprio índice da execução, então um job refeito dá
resultado idêntico.

Para **tempo**, porém, retomar numa sessão diferente mistura condições de
máquina. Se a corrida for interrompida no meio, o melhor é apagar a pasta
daquela varredura e refazer inteira.

## O que mandar de volta

A pasta `results\timing` completa. Cada varredura gera dois arquivos:

- `E<n>_results.csv` — uma linha por job, com `TimeSeconds` decomposto em
  `TimeDiversity`, `TimeVariation` e `TimeEvaluation`, mais `DistanceEvals`
- `E<n>_environment.csv` — processador, núcleos, sistema e versão do R

O segundo é o que documenta a procedência do hardware no artigo. Não esqueça
dele.
