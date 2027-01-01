"""Run: python3 test_propsearch.py"""
import propsearch as p

U = "https://x.com/plan"
BAN = "we can not accept: Cuba, Iran, Syria"
pages = {U: p.norm(BAN + ". " + "x " * 900 + "tab_title: $100K\nrow_label: Price\nval_text: $249\nMaximum Loss: 6% of your initial balance. Cap $2,000 per cycle")}


def rep(price="$249", quote="row_label: Price val_text: $249", text="Cap $2K", tq="cap $2,000 per cycle"):
    return {"headline": "One plan", "morocco": [{"firm": "A", "status": "Not on the banned list", "proof": [[U, BAN]]}], "plans": [{"name": "A", "price": price, "max_loss": 6, "proof": [[U, quote], [U, "maximum loss: 6% of your initial balance"]]}],
            "rules": [{"rule": "Cap", "status": "Limited", "text": text, "proof": [[U, tq]]}, {"rule": "Margin", "status": "Not stated"}]}


assert p.check(rep(), pages) == []
assert p.check(rep(price="$239"), pages)                          # number not in the quote
assert p.check(rep(quote="row_label: Price val_text: $24"), pages)  # cut number is not a match
assert p.check(rep(text="Cap $3K"), pages)
assert p.check({**rep(), "rules": [{"rule": "News", "status": "Allowed", "text": "Yes"}]}, pages)  # claim without proof
assert p.check({**rep(), "headline": "Only $99"}, pages)
def ma(status, proof, text=BAN):
    return p.check({**rep(), "morocco": [{"firm": "A", "status": status, "proof": proof}]}, {U: pages[U].replace(p.norm(BAN), p.norm(text))})


assert p.check({**rep(), "morocco": []}, pages)            # the Morocco answer is required
assert not ma("Not stated", []) and ma("Accepted", [[U, BAN]])  # "Accepted" must name Morocco
assert ma("Not on the banned list", [[U, BAN]], BAN + ", Morocco")  # list quoted without its last country
assert not ma("Not accepted", [[U, "Syria, Morocco"]], BAN + ", Morocco")
two = p.norm("tab_title: A\nPrice: $10\ntab_title: B\nPrice: $20")
assert p.on_page("tab_title: A ... Price: $10", two) and not p.on_page("tab_title: A ... Price: $20", two)  # right tab only
assert p.base("help.ftmo.com") == "ftmo.com" and p.base("www.a.co.uk") == "a.co.uk"
h = '<p>Hi</p><script>self.__next_f.push([1,"{\\"tab_title\\":\\"$$100K\\",\\"val_text\\":\\"$$249\\",\\"className\\":\\"x\\"}"])</script>'
assert p.embedded(h) == ["tab_title: $100K", "val_text: $249"], p.embedded(h)
assert p.embedded('<script>var t={"profit_target":"8%","fee":"$249"}</script>') == ["profit_target: 8%", "fee: $249"]
print("ok")
