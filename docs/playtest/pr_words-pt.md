Requested by Lucas

# Brazilian Portuguese, read from beginning to end (job C5)

Needs a review. The tests are still running.

**How far I read:** all 8916 lines in use in `locale/pt_BR.po`, once, from the first to the last, each beside its English line. **No native speaker has read it.** I am an AI; a player from Brazil may still hear things I do not.

## What was wrong

- One thing had two or three names: miners were "mineradores" and "mineiros" (which also means people from Minas Gerais), a piece of trash was a "peça" (the name of the Parts you collect), robot orders were "pedidos" and "encomendas", the Skimmers were "Coletores", Lumi's beam was "raio" and "feixe".
- A few lines said something else than the English, and one had lost half of its text.
- Some lines spoke to the player as "te" while the rest of the game says "você", and some used the other command form ("Espera", "Olha").
- Some names of birds and tools were the European or a rare one.
- Curly and straight quotes were mixed.

## What changed

Only `locale/pt_BR.po`, 254 translated lines. No line moved, no English touched. And this text.

## Ten examples

| English | Before | After |
|---|---|---|
| Only big pieces left. | Só sobraram peças grandes. | Só sobraram pedaços grandes. |
| No Baler yet. Bring your chest to the bin. | Ainda sem enfardadeira. Leve seu baú até a lixeira. | Você ainda não tem a Enfardadeira. Esvazie o baú na lixeira. |
| Pin goal | Fixar meta | Fixar objetivo |
| Skimmers | Coletores | Skimmers |
| New orders are on hold. Switch off the shuttle to build again. | Novos pedidos em espera. Desative o transporte para voltar a fabricar. | Novas encomendas em espera. Desative o transporte para voltar a montar. |
| ... I'll guide you up, Lumi. | ... Eu te guio, Lumi. | ... Eu guio você, Lumi. |
| Look stick dead zone | Zona morta ao olhar | Zona morta da câmera |
| Wait. Hold it up to the light. | Espera. Segura contra a luz. | Espere. Segure contra a luz. |
| Pattern (of the paint) | Padrão (also "default") | Estampa |
| Gives fuel {fuel} and power {power} | Dá combustível {fuel} e energia {power} | Dá {fuel} de combustível e {power} de energia |

## The 20 worst lines repaired

1. "The miners drilled for heat for years" read like "drilled years ago": Os mineiros perfuraram anos atrás de calor → Os mineradores perfuraram por anos em busca de calor.
2. The crew's bench on Rime had lost "I think they were joking. Half.": the whole text is there now.
3. "Weather is mostly knots" read like "is made of us": o tempo é quase todo feito de nós → meteorologia é quase só desatar nós.
4. "Growing ground" (the place to look for some animals) read like farmland: solo em cultivo → solo onde algo cresce.
5. "The crew is standing up straight beside it": está toda ereta ao lado → está ao lado, em posição de sentido.
6. The memos of the mine on Rime were "warnings": A V I S O → M E M O, avisos → memorandos.
7. Black-headed Gull had its European name, which reads like "winch": Guincho-comum → Gaivota-de-capuz.
8. "I counted them out again" was word for word: Contei todas para fora de novo → Tirei todas de novo, uma por uma.
9. "Nothing left to fetch" was hard to follow: Não falta buscar nada → Não falta mais nada para buscar.
10. "On the check, it makes 50% more": Na hora da marca, rende → Se acertar a marca, rende.
11. "Bring your chest to the bin" now says what to do there: Leve seu baú até a lixeira → Esvazie o baú na lixeira.
12. "Only big pieces left" spoke of Parts: peças grandes → pedaços grandes.
13. The paint pattern was called "default": Padrão → Estampa.
14. The View button of a controller was "eyesight": Visão → Exibir.
15. "Second-floor windows" were one floor too low for Brazil: primeiro andar → segundo andar.
16. "Below decks" was "down there, on the deck": no convés → nos conveses inferiores.
17. "Your beam can melt it, slowly. Heaters do it properly.": Seu raio derrete, devagar. Aquecedores fazem isso direito. → Seu feixe derrete o gelo, devagar. Com aquecedores fica bem feito.
18. Rabbits that "freeze" turned to ice: congelam → ficam imóveis.
19. "Nobody tell them" read like "nobody tells them": Ninguém conta para eles → Que ninguém conte para eles.
20. Lightning "melted the sand into glass" was word for word: raios derreteram a areia em vidro → os raios derreteram a areia e a transformaram em vidro.

## One name for each thing

trash = lixo · piece of trash = pedaço · Parts = peças · workbench = bancada · Bot Bay = Baia de robôs · Baler = Enfardadeira · bale = fardo · scale = balança · bin = lixeira · chest = baú · goal = objetivo · Requests = pedidos · orders for robots and freight = encomendas · Request Board = Quadro de pedidos · Locker = Armário · Robot Command = Comando dos robôs · cleaner = limpador · beam = feixe · pin = marcador · memo = memorando · miner = minerador · canteen = cantina · hopper = funil · tanker = nave-tanque · Codex = Códice.

Names of robot models stay English. Landmarks and machines "despertam", bases "acordam", as an earlier reading had decided. The player is always "você".

## Tested

Still running; the results follow here.

## UNTESTED

- Not seen in the drawn game. Whether a longer line still fits its button is only judged by the length of the text.
- `tools/words/check.py` was not run: there is no Python on this laptop.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
