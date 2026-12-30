<p align="center"><img src="icon/uamba.png" width="160" alt="UAmba icon"></p>

# UAmba

**English** · [Українська](README.uk.md) · [Русский](README.ru.md)

UAmba is a free Mac app that fixes text typed in the wrong keyboard layout. It works with English, Ukrainian and Russian.

You type `ghbdsn` and get `привіт`. The layout switches too, so you just keep typing.

<p align="center"><img src="docs/demo.gif" width="600" alt="A chat where ghbdsn turns into привіт while it is being typed"></p>

**[Download for Mac](https://github.com/kitalik/uamba/releases/latest)** (macOS 13 or later, Apple silicon and Intel)

## How to use it

- **Just type.** UAmba usually spots the wrong layout by the third or fourth letter. It fixes short words when you press Space or Enter.
- **Option:** next language. If you're in the middle of a word, the word is rewritten too.
- **Option right after a fix:** brings back what you typed. Press it again to see the other languages.
- **Shift twice:** rewrites the last word or the selected text.

Fixes are off in terminals and code editors. You can turn them off in any other app from the menu.

## Install

1. Open the downloaded file and drag UAmba onto Applications.
2. Open UAmba and confirm when macOS asks. The app is signed and notarized by Apple.
3. In the window that opens, click **Open settings** and turn UAmba on in the list. Then try it right there: type `ghbdsn`.

Closed the window too soon? Open UAmba from Applications again. The switch is in System Settings → Privacy & Security → Accessibility.

If you use another layout switcher, quit it first. Two of them would keep fixing each other's words.

## Updating

UAmba doesn't go online, so it can't update itself. Click EN, UA or RU in the menu bar and choose **Check for updates…**: it opens the download page in your browser and shows which version you have.

To update, quit UAmba, drag the new one onto Applications and open it. You don't need to give access again.

## Privacy

To fix words, UAmba has to see the keys you press. That's why macOS asks for Accessibility access.

- It contains no networking code and never connects to the internet.
- It doesn't save what you type. It keeps the last few words in memory and forgets them when you click or switch apps.
- The code is here, so you can check.

## Known limits

- Some words are spelled with the same keys in two languages: `keys` is also `луны`. When the sentence doesn't make it clear, UAmba leaves the word alone. Press Option.
- Short abbreviations typed in the wrong layout often need Option too.

If UAmba keeps getting a word wrong, [open an issue](https://github.com/kitalik/uamba/issues).

## Say thanks

UAmba is free, and everyone gets the same app. If it saves you some retyping, you can leave a tip.

- **Card, Apple Pay or Google Pay:** [monobank jar](https://send.monobank.ua/jar/NZnwBxeZJ). The bank may decline some cards issued outside Ukraine.
- **USDT, Ethereum (ERC20) network only:** `0x316cfdbb93d2a282aa1b79c4a70a927ebb29b4cd`<br>
  Anything sent on another network may be lost.

## Build it yourself

You need Xcode 26 or later.

```bash
./make.sh          # builds dist/UAmba.app
swift build -c release && .build/release/corecheck && .build/release/livecheck   # tests
```

The dictionaries in `Resources/` are ready to use. To rebuild them: `brew install aspell && ./tools/fetch_words.sh && python3 tools/build_data.py`.

The code was written with [Claude](https://claude.com/claude-code). It's under the [MIT License](LICENSE); the dictionaries have [their own licenses](THIRD-PARTY.md).
