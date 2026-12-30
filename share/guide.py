#!/usr/bin/env python3
"""Инструкция по установке на трёх языках → share/out/*.pdf. Запуск: python3 share/guide.py"""
import os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, 'out')
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
CSS = '''@page{size:A4;margin:0}*{box-sizing:border-box;margin:0;padding:0}
body{width:210mm;height:297mm;font:10.8pt/1.45 -apple-system,"SF Pro Text","Helvetica Neue",sans-serif;color:#101b3d;background:#fbfaf5;-webkit-print-color-adjust:exact;position:relative;overflow:hidden}
header{height:43mm;padding:0 16mm;display:flex;align-items:center;gap:9mm;color:#fff6e2;background:linear-gradient(118deg,#2f8cff,#1450d8 48%,#0a1e6e)}
header img{width:33mm;height:33mm}h1{font-weight:800;font-size:32pt;line-height:1;letter-spacing:-.02em}header p{font-size:12.6pt;line-height:1.36;margin-top:2.6mm;max-width:118mm}
main{padding:8mm 16mm 0}h2{font-weight:750;font-size:15pt;line-height:1.2;margin-bottom:3.4mm}.pre{font-size:10.2pt;color:#4d5a80;margin:-1mm 0 5mm}
ol{list-style:none;counter-reset:n}ol>li{counter-increment:n;position:relative;padding:0 0 4.6mm 13mm}
ol>li:before{content:counter(n);position:absolute;left:0;top:-.4mm;width:8.6mm;height:8.6mm;border-radius:50%;background:#1450d8;color:#fff;font-weight:700;font-size:12pt;line-height:8.6mm;text-align:center}
b.t{display:block;font-size:12pt;margin-bottom:.6mm}.p{font-weight:600}
.use{display:grid;grid-template-columns:1fr 1fr;gap:5mm 6mm;margin:1mm 0 8mm}.use div{border-top:1.1mm solid #ffd028;padding-top:2.6mm;font-size:10.3pt}.use b{display:block;font-size:11.6pt;margin-bottom:.8mm}
.use div:nth-child(2){border-color:#1450d8}.use div:nth-child(3){border-color:#5cc8ff}.use div:nth-child(4){border-color:#0a1e6e}
kbd{display:inline-block;font:inherit;font-weight:650;font-size:10pt;line-height:1;background:#fff;border:.3mm solid #c3cbe2;border-bottom-width:.8mm;border-radius:1.4mm;padding:1.1mm 2mm}
table{width:100%;border-collapse:collapse;font-size:10.2pt}td{padding:1.8mm 0;border-top:.25mm solid #dcdfea;vertical-align:top}td:first-child{width:56mm;font-weight:650;padding-right:5mm}
footer{position:absolute;left:16mm;right:16mm;bottom:9mm;font-size:9.5pt;color:#4d5a80}'''
A = ' → '
G = {
 'en': dict(file='How to install', lead='Fixes text typed in the wrong keyboard layout. You type “ghbdsn” and get “привіт”.', inst='Install',
   pre='You need macOS 13 or later (Apple menu → About This Mac). Quit any other layout switcher first.',
   steps=[('Drag UAmba onto Applications', 'Both icons are in this window. Then open UAmba from Applications. macOS will ask you to confirm: click <span class="p">Open</span>.'),
          ('Turn on one switch', 'A window opens. Click <span class="p">Open settings</span> and turn on UAmba in the list.'),
          ('Try it right there', 'Type <span class="p">ghbdsn</span> in the same window and watch it turn into “привіт”. Tick <span class="p">Open at login</span> to start UAmba with your Mac.')],
   use='How to use it', cards=[('Just type', 'A word in the wrong layout fixes itself.'), ('<kbd>⌥ Option</kbd>', 'Next language. An unfinished word is rewritten too.'),
          ('<kbd>⌥ Option</kbd> right after a fix', 'Brings back what you typed. Press again for the other languages.'), ('<kbd>⇧ Shift</kbd> twice', 'Rewrites the last word or the selected text.')],
   bad='If something’s wrong', rows=[('No window, or you closed it', f'Open UAmba from Applications again. The switch is in System Settings{A}Privacy & Security{A}Accessibility.'), ('The letters are dimmed', 'Click them. The first line of the menu says what’s missing.'), ('A language is missing', f'Add it in System Settings{A}Keyboard{A}Input Sources.'),
          ('It’s quiet in one app', 'Open that app, click the letters and untick “Don’t fix in…”.')],
   foot='UAmba works offline and doesn’t save what you type. It needs access only to see key presses and fix words.'),
 'uk': dict(file='Як встановити', lead='Виправляє текст, набраний не в тій розкладці. Набрали «ghbdsn» — вийшло «привіт».', inst='Встановлення',
   pre='Потрібна macOS 13 або новіша (меню з яблуком → «Про цей Mac»). Інші перемикачі розкладки спершу закрийте.',
   steps=[('Перетягніть UAmba на папку «Програми»', 'Обидва значки в цьому ж вікні. Потім запустіть UAmba з «Програм». macOS попросить підтвердження: натисніть <span class="p">«Відкрити»</span>.'),
          ('Увімкніть один перемикач', 'Відкриється вікно. Натисніть <span class="p">«Відкрити параметри»</span> й увімкніть UAmba у списку.'),
          ('Спробуйте просто там', 'Наберіть у цьому ж вікні <span class="p">ghbdsn</span>, вийде «привіт». Поставте галочку <span class="p">«Запускати під час входу»</span>, щоб UAmba вмикалася разом із Mac.')],
   use='Як користуватися', cards=[('Просто пишіть', 'Слово не в тій розкладці виправиться саме.'), ('<kbd>⌥ Option</kbd>', 'Наступна мова. Недописане слово теж перепишеться.'),
          ('<kbd>⌥ Option</kbd> одразу після виправлення', 'Повертає те, що ви набрали. Ще раз — інші мови.'), ('<kbd>⇧ Shift</kbd> двічі', 'Переписує останнє слово або виділений текст.')],
   bad='Якщо щось не так', rows=[('Вікна немає або ви його закрили', f'Запустіть UAmba з «Програм» ще раз. Перемикач лежить у Системних параметрах: Приватність і безпека{A}Доступність.'), ('Літери вгорі тьмяні', 'Натисніть на них. У першому рядку меню написано, чого бракує.'), ('Немає потрібної мови', f'Додайте її в Системних параметрах: Клавіатура{A}Джерела вводу.'),
          ('Мовчить в одній програмі', 'Відкрийте цю програму, натисніть на літери вгорі й зніміть галочку «Не виправляти в…».')],
   foot='UAmba працює без інтернету й не зберігає набране. Доступ потрібен лише для того, щоб бачити натискання клавіш і виправляти слова.'),
 'ru': dict(file='Как установить', lead='Исправляет текст, набранный не в той раскладке. Набрали «ghbdtn» — получилось «привет».', inst='Установка',
   pre='Нужна macOS 13 или новее (меню с яблоком → «Об этом Mac»). Другие переключатели раскладки сначала закройте.',
   steps=[('Перетащите UAmba на папку «Программы»', 'Оба значка в этом же окне. Потом запустите UAmba из «Программ». macOS попросит подтверждение: нажмите <span class="p">«Открыть»</span>.'),
          ('Включите один переключатель', 'Откроется окно. Нажмите <span class="p">«Открыть настройки»</span> и включите UAmba в списке.'),
          ('Попробуйте прямо там', 'Наберите в этом же окне <span class="p">ghbdtn</span>, получится «привет». Поставьте галочку <span class="p">«Запускать при входе»</span>, чтобы UAmba включалась вместе с Mac.')],
   use='Как пользоваться', cards=[('Просто пишите', 'Слово не в той раскладке исправится само.'), ('<kbd>⌥ Option</kbd>', 'Следующий язык. Недописанное слово тоже перепишется.'),
          ('<kbd>⌥ Option</kbd> сразу после исправления', 'Возвращает то, что вы набрали. Ещё раз — другие языки.'), ('<kbd>⇧ Shift</kbd> дважды', 'Переписывает последнее слово или выделенный текст.')],
   bad='Если что-то не так', rows=[('Окна нет или вы его закрыли', f'Запустите UAmba из «Программ» ещё раз. Переключатель лежит в Системных настройках: Конфиденциальность и безопасность{A}Универсальный доступ.'), ('Буквы вверху тусклые', 'Нажмите на них. В первой строке меню написано, чего не хватает.'), ('Нет нужного языка', f'Добавьте его в Системных настройках: Клавиатура{A}Источники ввода.'),
          ('Молчит в программе', 'Откройте эту программу, нажмите на буквы вверху и снимите галочку «Не исправлять в…».')],
   foot='UAmba работает без интернета и не сохраняет набранное. Доступ нужен только для того, чтобы видеть нажатия клавиш и исправлять слова.')}
def make(l):
    g = G[l]; icon = 'file://' + quote(os.path.join(HERE, '..', 'icon', 'uamba.png'))
    h = f'<!DOCTYPE html><html lang="{l}"><meta charset="utf-8"><title>UAmba</title><style>{CSS}</style><body><header><img src="{icon}"><div><h1>UAmba</h1><p>{g["lead"]}</p></div></header><main><h2>{g["inst"]}</h2><p class="pre">{g["pre"]}</p><ol>'
    h += ''.join(f'<li><b class="t">{a}</b>{b}</li>' for a, b in g['steps']) + f'</ol><h2 style="margin-top:3mm">{g["use"]}</h2><div class="use">' + ''.join(f'<div><b>{a}</b>{b}</div>' for a, b in g['cards'])
    h += f'</div><h2>{g["bad"]}</h2><table>' + ''.join(f'<tr><td>{a}</td><td>{b}</td></tr>' for a, b in g['rows']) + f'</table></main><footer>{g["foot"]}</footer></body></html>'
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        f = os.path.join(t, 'g.html'); open(f, 'w', encoding='utf-8').write(h); pdf = os.path.join(OUT, g['file'] + '.pdf')
        subprocess.run([CHROME, '--headless=new', f'--user-data-dir={t}/c', '--allow-file-access-from-files', '--no-pdf-header-footer', f'--print-to-pdf={pdf}', 'file://' + quote(f)], check=True, capture_output=True, timeout=50)
    return pdf
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    with ThreadPoolExecutor(3) as p: print('\n'.join(p.map(make, G)))
