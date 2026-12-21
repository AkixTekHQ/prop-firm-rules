# Prop firm rules, verified daily

Daily loss, max loss and profit target rules of popular prop firm evaluations, as JSON and CSV. A script opens each firm's **own** rules page every day and compares the numbers with this table. If a number or its wording changes, the row is marked `under review` until a person has checked the source.

Not affiliated with any firm listed. Firms change rules without notice: always read the firm's page before you trade.

| Program | Profit target | Daily loss | Max loss | Max loss type | Min. trading days | Last verified | Source |
|---|---|---|---|---|---|---|---|
| FTMO 1-Step | 10% | 3% | 10% | end-of-day trailing | – | 2026-12-21 | [link](https://ftmo.com/en/trading-objectives/) |
| FTMO 2-Step | 10% / 5% | 5% | 10% | static | 4 per phase | 2026-12-21 | [link](https://ftmo.com/en/trading-objectives/) |
| FTMO Instant | – | 3% | 10% | trailing (closed balance) | – | 2026-12-21 | [link](https://ftmo.com/en/trading-objectives/) |
| FundedNext Stellar 2-Step | 8% / 5% | 5% | 10% | static | 5 per phase | 2026-12-21 | [link](https://help.fundednext.com/en/articles/17255124-stellar-2-step-challenge) |
| FundedNext Stellar Lite | 8% / 4% | 4% | 8% | static | 2 per phase | 2026-12-21 | [link](https://help.fundednext.com/en/articles/17253939-stellar-lite-account) |
| FundedNext Stellar 1-Step | 10% | 3% | 6% | static | 2 | 2026-12-21 | [link](https://help.fundednext.com/en/articles/17252927) |
| The5ers High Stakes | 10% / 5% | 5% | 10% | not stated | 3 profitable | 2026-12-21 | [link](https://the5ers.com/high-stakes/) |
| The5ers Hyper Growth | 10% | 3% | 6% | not stated | – | 2026-12-21 | [link](https://the5ers.com/hyper-growth/) |
| E8 One | 6% | 3% | 4% | trailing, locks at initial balance | – | 2026-12-21 | [link](https://help.e8markets.com/en/articles/11775980-e8-one) |
| E8 Pro | 8% | 2.5% | 8% | static | – | 2026-12-21 | [link](https://help.e8markets.com/en/articles/15274219-e8-pro) |
| Alpha Pro 6% | 6% / 6% | 3% | 6% | static | 3 per phase | 2026-12-21 | [link](https://alphacapitalgroup.uk/product/2-step) |
| Alpha Pro 8% | 8% / 5% | 4% | 8% | static | 3 per phase | 2026-12-21 | [link](https://alphacapitalgroup.uk/product/2-step) |
| Alpha Pro 10% | 10% / 5% | 5% | 10% | static | 3 per phase | 2026-12-21 | [link](https://alphacapitalgroup.uk/product/2-step) |
| Alpha Swing | 10% / 5% | 5% | 10% | static | 3 per phase | 2026-12-21 | [link](https://alphacapitalgroup.uk/product/2-step) |
| Blue Guardian 1 Step Standard | 9% | 4% | 6% | trailing, locks at initial balance | 3 | 2026-12-21 | [link](https://blueguardian.com/faq/articles/18426782-1-step-standard-rules) |

`–` means the firm's page does not state it, or no such rule applies.

## Use the data

- JSON: [`data/prop-firm-rules.json`](data/prop-firm-rules.json)
- CSV: [`data/prop-firm-rules.csv`](data/prop-firm-rules.csv)
- Same table with explanations: [akixtek.com/rules/compare](https://akixtek.com/rules/compare/)

```python
import json
rules = json.load(open("data/prop-firm-rules.json"))["programs"]
print([r["program"] for r in rules if r["max_loss_type"] == "static"])
```

## Rule changes

- **2026-10-12** FTMO 1-Step, Consistency: best day at most 50% of the profit from winning days → best day at most 50% of total profit, losing days included; orders from 12 Oct 2026 ([source](https://ftmo.com/en/blog/trading-updates/trading-update-8-oct-2026/))

## Tools in this repo

**`python/limits.py`** shows the dollar limits of a program, and the largest lot size that keeps a stop-out inside the room you have left today. No dependencies.

```
python python/limits.py ftmo-2step --balance 100000 --day-start 101500 --equity 100900 --stop-points 500 --point-value 1
```

**`mql5/RuleGuard.mq5`** is an open-source MetaTrader 5 Expert Advisor that watches equity against a daily loss and max drawdown limit, and closes positions at a buffer before the limit. It never opens trades. Compile it in MetaEditor and test it on a demo account first. It cannot protect an account while the terminal is closed or Algo Trading is off, and fast markets can slip past any limit.

Some firms restrict Expert Advisors, including ones that only manage risk. See [which prop firms allow EAs](https://akixtek.com/which-prop-firms-allow-eas/).

## Found a mistake?

Open an issue with a link to the firm's page.

## License

Data: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), please credit AkixTek with a link to this repo or akixtek.com. Code: MIT, see [LICENSE](LICENSE).

Maintained by [AkixTek](https://akixtek.com/), which makes risk tools for MetaTrader 5. Information only, not financial advice.
