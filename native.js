// تنبيهات الأذان في Android (تخدم حتى والتطبيق مسكر)
(function () {
  const C = window.Capacitor;
  if (!C || !C.isNativePlatform()) return; // في المتصفح ما يدير والو
  const LN = C.Plugins.LocalNotifications;
  let busy = false;

  async function schedule() {
    if (busy) return;
    busy = true;
    try {
      // نمسحو المبرمج من قبل
      const old = await LN.getPending();
      if (old.notifications.length) await LN.cancel({ notifications: old.notifications });
      if (!cfg.adhan.on) return;

      let p = await LN.requestPermissions();
      if (p.display !== 'granted') return;

      const sounds = MUEZ.map(m => m[2].replace('.mp3', ''));
      for (const s of sounds) {
      await LN.createChannel({
        id: 'adhan_' + s, name: 'الأذان ' + s, importance: 5,
        sound: s + '.mp3', vibration: true
      });
      }
      const pick = () => {
        const i = MUEZ.findIndex(m => m[0] === cfg.adhan.muez);
        return i >= 0 ? sounds[i] : sounds[Math.floor(Math.random() * sounds.length)];
      };

      const n = nowIn(place), list = [];
      let id = 1;
      for (let i = 0; i < 7; i++) {          // 7 أيام لقدام
        const t = dayAt(n, i).f;
        for (const [k, name] of NAMES) {
          if (!cfg.adhan.prayers[k]) continue;
          // t[k] بالدقائق من منتصف الليل (توقيت التيليفون)
          const at = new Date(n.y, n.m - 1, n.d + i, 0, t[k]);
          if (at <= new Date()) continue;
          list.push({
            id: id++, channelId: 'adhan_' + pick(),
            title: 'حان وقت صلاة ' + name,
            body: 'حان الآن وقت صلاة ' + name + ' 🕌',
            schedule: { at, allowWhileIdle: true }
          });
        }
      }
      if (list.length) await LN.schedule({ notifications: list });
    } catch (e) {
      console.error('adhan', e);
    } finally {
      busy = false;
    }
  }

  // نعاودو البرمجة كي يتحل التطبيق ولا يتبدل إعداد
  setTimeout(schedule, 1500);
  document.addEventListener('visibilitychange', schedule);
  document.addEventListener('change', () => setTimeout(schedule, 500));
})();
