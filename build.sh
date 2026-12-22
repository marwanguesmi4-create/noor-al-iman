set -e
mkdir -p www/mushaf
cp index.html native.js www/

# المصحف: من الـPDF (الصفحات 4 إلى 607) إلى صور
gh release download --pattern '*.pdf' --output mushaf.pdf
pdftoppm -jpeg -jpegopt quality=65 -scale-to-x 800 -scale-to-y -1 -f 4 -l 607 mushaf.pdf tmp
i=1; for f in $(ls tmp-*.jpg | sort); do mv $f www/mushaf/page$i.jpg; i=$((i+1)); done

# نص القرآن (حفص): 604 صفحة داخل التطبيق
mkdir -p www/quran www/fonts
for n in $(seq 1 604); do
  curl -fsSL --retry 6 --retry-all-errors --retry-delay 5 "https://api.alquran.cloud/v1/page/$n/quran-uthmani" -o www/quran/$n.json
  sleep 0.3
done
F=$(find /usr/share/fonts -iname 'amiri-regular.*' | head -1)
if [ -n "$F" ]; then cp "$F" www/fonts/amiri.ttf; fi

# أصوات الأذان
cat > adhans.py <<'PY'
import json, shutil, subprocess, urllib.parse
BASE='https://alqol.com/wp-content/uploads/2016/03/'
L=[
    ('رياض الجزائري', '317698.mp3'),
    ('محمد الإبراهيمي', 'الأذان-بصوت-الشيخ-محمد-الإبراهيمي-الجزائري.mp3'),
    ('إلياس آيت سي العربي', 'Maliki-Adhan-by-Shaykh-Ilyas-Ait-Si-al-Arabi-Algiers-Algeria-الأذان-المغاربي-الجزائري-العاصمي.mp3'),
    ('عبد الحكيم الجزائري', 'الآذان-من-قناة-الخبر-KBC-الجزائرية-بصوت-وغرافيك-رائع-بصوت-الشيخ-عبد-الحكيم-الجزائري.mp3'),
    ('ياسين الجزائري', 'الآذان-بصوت-الشيخ-ياسين-الجزائري.wmv.mp3'),
    ('مراد دبياش', 'الأذان-بصوت-الشيخ-مراد-دبياش-جميل.mp3'),
    ('إدريس', 'أذان-ادريس-من-الجزائر.mp3'),
    ('القارئ أمين', 'الأذان-للشيخ-القارئ-أمين-من-مسجد-الرحمة.mp3'),
    ('حامد سمير (الفجر)', 'آذان-صلاة-الفجر-من-قلب-الجزائر.mp3'),
    ('عمر الجزائري', 'أذان-بصوت-الشيخ-عمر-الجزائري.mp3'),
    ('يوسف أبو عبد السميع', 'يوسف-أبو-عبد-السميع-الجزائري.mp3'),
]
shutil.copy('3959e8c5f5d2.mp3','www/adhan1.mp3')
shutil.copy('54944191e2e2.mp3','www/adhan2.mp3')
m=[['a1','أبو ياسر الجزائري','adhan1.mp3'],['a2','أذان ٢','adhan2.mp3']]
for i,(name,f) in enumerate(L,3):
    r=subprocess.run(['curl','-fsSL','--retry','4','-A','Mozilla/5.0',BASE+urllib.parse.quote(f),'-o',f'www/adhan{i}.mp3'])
    if r.returncode==0: m.append([f'a{i}',name,f'adhan{i}.mp3'])
    else: print('::warning::ما تحملش:',name)
json.dump(m,open('muez.json','w'),ensure_ascii=False)
PY
python3 adhans.py

cat > patch.py <<'PY'
import re
p='www/index.html'; s=open(p,encoding='utf-8').read()
m=open('muez.json',encoding='utf-8').read()
s,a=re.subn(r"const MUEZ=\[\[.*?\]\];", lambda _:'const MUEZ='+m+';', s, count=1, flags=re.S)
s=s.replace("'a9'","'a1'")
s,b=re.subn(r"im\.src='https://upload\.wikimedia[^;]*;", "im.src='mushaf/page'+n+'.jpg';", s)
s,c=re.subn(r"'https://api\.alquran\.cloud/v1/page/'\+n\+'/quran-uthmani'", "'quran/'+n+'.json'", s)
assert a and b and c, 'patch failed'
s=s.replace('</head>', "<style>@font-face{font-family:'Amiri';src:url('fonts/amiri.ttf')}</style></head>", 1) if '</head>' in s else "<style>@font-face{font-family:'Amiri';src:url('fonts/amiri.ttf')}</style>"+s
i=s.rfind('</body>'); s=s[:i]+'<script src="native.js"></script>'+s[i:]
open(p,'w',encoding='utf-8').write(s)
PY
python3 patch.py

npm init -y
npm i @capacitor/core@8 @capacitor/android@8 @capacitor/local-notifications@8
npm i -D @capacitor/cli@8
npx cap init "نور الإيمان" dz.nooraliman.app --web-dir www
npx cap add android

M=android/app/src/main/AndroidManifest.xml
for P in POST_NOTIFICATIONS SCHEDULE_EXACT_ALARM ACCESS_COARSE_LOCATION ACCESS_FINE_LOCATION; do
  sed -i "s|<application|<uses-permission android:name=\"android.permission.$P\"/>\n    <application|" $M
done

R=android/app/src/main/res
mkdir -p $R/raw
cp www/adhan*.mp3 $R/raw/

if [ -f icon.png ]; then
  BG="#$(convert icon.png -format '%[hex:p{5,5}]' info: | cut -c1-6)"
  for D in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
    IFS=: read N S F <<< "$D"; I=$((F*72/100))
    convert icon.png -resize ${S}x${S} $R/mipmap-$N/ic_launcher.png
    cp $R/mipmap-$N/ic_launcher.png $R/mipmap-$N/ic_launcher_round.png
    convert icon.png -resize ${I}x${I} -background "$BG" -gravity center -extent ${F}x${F} $R/mipmap-$N/ic_launcher_foreground.png
  done
  echo "<resources><color name=\"ic_launcher_background\">$BG</color></resources>" > $R/values/ic_launcher_background.xml
fi

npx cap sync
cd android && ./gradlew assembleDebug
