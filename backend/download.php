<?php
require_once __DIR__ . '/helpers/settings.php';

function apk_info($app) {
    return [
        'filename'    => AppSettings::get("apk_{$app}_filename",    ''),
        'version'     => AppSettings::get("apk_{$app}_version",     ''),
        'size'        => AppSettings::get("apk_{$app}_size",        ''),
        'notes'       => AppSettings::get("apk_{$app}_notes",       ''),
        'uploaded_at' => AppSettings::get("apk_{$app}_uploaded_at", ''),
    ];
}

function fmt_bytes($b) {
    $b = (int)$b;
    if ($b <= 0) return '';
    if ($b < 1048576) return round($b / 1024, 1) . ' KB';
    return round($b / 1048576, 1) . ' MB';
}

function fmt_date($utc) {
    if (!$utc) return '';
    try {
        $d = new DateTime($utc, new DateTimeZone('UTC'));
        $d->setTimezone(new DateTimeZone('Asia/Kolkata'));
        return $d->format('d M Y');
    } catch (Exception $e) { return ''; }
}

function e($v) { return htmlspecialchars((string)$v, ENT_QUOTES, 'UTF-8'); }

$client     = apk_info('client');
$consultant = apk_info('consultant');

$scheme  = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https' : 'http';
$baseUrl = $scheme . '://' . $_SERVER['HTTP_HOST'];
$subPath = rtrim(dirname($_SERVER['REQUEST_URI']), '/');

function dl_url($baseUrl, $subPath, $filename) {
    return $baseUrl . $subPath . '/uploads/apk/' . rawurlencode($filename);
}
?><!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Ank Talks — Expert Advice, Anytime</title>
<meta name="description" content="Connect with verified experts for instant video and audio consultations. Download Ank Talks for Android.">
<script src="https://cdn.tailwindcss.com"></script>
<style>
  :root {
    --teal:   #14B8A6;
    --teal-d: #0F766E;
    --teal-l: #2DD4BF;
    --bg:     #0B0F19;
    --surf:   #161F30;
    --border: #283548;
    --muted:  #94A3B8;
  }
  * { box-sizing: border-box; }
  html { scroll-behavior: smooth; }
  body {
    margin: 0;
    background: var(--bg);
    color: #F8FAFC;
    font-family: system-ui, -apple-system, 'Segoe UI', sans-serif;
    -webkit-font-smoothing: antialiased;
  }

  /* ── gradient blob background ── */
  .hero-bg {
    background:
      radial-gradient(ellipse 80% 60% at 50% -10%, rgba(20,184,166,.18) 0%, transparent 70%),
      radial-gradient(ellipse 50% 40% at 80% 60%, rgba(59,130,246,.10) 0%, transparent 60%),
      var(--bg);
  }

  /* ── glass card ── */
  .glass {
    background: rgba(22,31,48,.8);
    border: 1px solid rgba(40,53,72,.9);
    backdrop-filter: blur(16px);
  }

  /* ── teal button ── */
  .btn-teal {
    display: inline-flex; align-items: center; justify-content: center; gap: .5rem;
    background: var(--teal); color: #fff; font-weight: 600; border-radius: .875rem;
    transition: background .2s, transform .15s;
    text-decoration: none;
  }
  .btn-teal:hover { background: var(--teal-d); transform: translateY(-1px); }

  /* ── outline button ── */
  .btn-outline {
    display: inline-flex; align-items: center; justify-content: center; gap: .5rem;
    border: 1px solid var(--border); color: var(--muted); font-weight: 500;
    border-radius: .875rem; background: transparent; transition: border-color .2s, color .2s;
    text-decoration: none;
  }
  .btn-outline:hover { border-color: var(--teal); color: var(--teal-l); }

  /* ── feature icon ring ── */
  .feat-icon {
    width: 2.75rem; height: 2.75rem; border-radius: .75rem; flex-shrink: 0;
    display: flex; align-items: center; justify-content: center;
    background: rgba(20,184,166,.12); border: 1px solid rgba(20,184,166,.2);
  }

  /* ── gradient text ── */
  .grad-text {
    background: linear-gradient(135deg, var(--teal-l) 0%, var(--teal) 60%, #60A5FA 100%);
    -webkit-background-clip: text; -webkit-text-fill-color: transparent;
    background-clip: text;
  }

  /* ── floating app badge ── */
  .app-badge {
    background: rgba(22,31,48,.9);
    border: 1px solid var(--border);
    border-radius: 1rem;
    backdrop-filter: blur(12px);
  }

  /* ── download card ── */
  .dl-card {
    background: var(--surf);
    border: 1px solid var(--border);
    border-radius: 1.25rem;
    transition: border-color .25s, box-shadow .25s;
    overflow: hidden;
  }
  .dl-card:hover { border-color: var(--teal); box-shadow: 0 0 32px rgba(20,184,166,.12); }

  /* ── divider ── */
  .divider { border-color: var(--border); }

  /* ── nav ── */
  nav { border-bottom: 1px solid rgba(40,53,72,.6); background: rgba(11,15,25,.85); backdrop-filter: blur(16px); }

  /* ── step circle ── */
  .step-circle {
    width: 2.25rem; height: 2.25rem; border-radius: 50%; background: rgba(20,184,166,.15);
    border: 1px solid rgba(20,184,166,.3); color: var(--teal);
    display: flex; align-items: center; justify-content: center;
    font-weight: 700; font-size: .875rem; flex-shrink: 0;
  }
</style>
</head>
<body>

<!-- ══════════════════════════════════
     NAV
══════════════════════════════════ -->
<nav class="sticky top-0 z-50">
  <div class="max-w-6xl mx-auto px-5 h-16 flex items-center justify-between">
    <div class="flex items-center gap-2.5">
      <div class="w-8 h-8 rounded-lg flex items-center justify-center" style="background:var(--teal)">
        <svg class="w-4.5 h-4.5 text-white" style="width:1.1rem;height:1.1rem" fill="none" stroke="white" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.2"
                d="M8 10h.01M12 10h.01M16 10h.01M9 16H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-5l-5 4v-4z"/>
        </svg>
      </div>
      <span class="font-bold text-white text-lg tracking-tight">Ank Talks</span>
    </div>
    <a href="#download"
       class="btn-teal text-sm px-4 py-2" style="border-radius:.75rem">
      <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
              d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"/>
      </svg>
      Download
    </a>
  </div>
</nav>

<!-- ══════════════════════════════════
     HERO
══════════════════════════════════ -->
<section class="hero-bg pt-24 pb-20 px-5 text-center">
  <div class="max-w-3xl mx-auto">

    <!-- Badge -->
    <div class="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full text-xs font-semibold mb-6"
         style="background:rgba(20,184,166,.1);border:1px solid rgba(20,184,166,.25);color:var(--teal-l)">
      <span class="w-1.5 h-1.5 rounded-full bg-current animate-pulse inline-block"></span>
      Now available for Android
    </div>

    <h1 class="text-4xl sm:text-5xl font-extrabold leading-tight tracking-tight mb-5">
      Expert Advice,<br>
      <span class="grad-text">Anytime You Need</span>
    </h1>

    <p class="text-slate-400 text-lg leading-relaxed max-w-xl mx-auto mb-10">
      Connect with verified professionals for instant video and audio consultations.
      Get answers from real experts — on your schedule.
    </p>

    <!-- CTA row -->
    <div class="flex flex-wrap items-center justify-center gap-3">
      <?php if (!empty($client['filename'])): ?>
      <a href="<?= e(dl_url($baseUrl, $subPath, $client['filename'])) ?>" download
         class="btn-teal text-base h-13 px-7" style="height:3.25rem;padding:0 1.75rem">
        <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"/>
        </svg>
        Download Client App
      </a>
      <?php endif; ?>
      <a href="#download" class="btn-outline text-sm h-11 px-5" style="height:2.75rem;padding:0 1.25rem">
        See all downloads
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"/>
        </svg>
      </a>
    </div>

    <!-- Version chips -->
    <div class="flex flex-wrap justify-center gap-3 mt-7 text-xs text-slate-500">
      <?php if ($client['version']): ?>
        <span>Client v<?= e($client['version']) ?></span>
        <span>·</span>
      <?php endif; ?>
      <?php if ($consultant['version']): ?>
        <span>Consultant v<?= e($consultant['version']) ?></span>
        <span>·</span>
      <?php endif; ?>
      <span>Android APK</span>
    </div>
  </div>
</section>

<!-- ══════════════════════════════════
     FEATURES
══════════════════════════════════ -->
<section class="py-20 px-5">
  <div class="max-w-5xl mx-auto">

    <div class="text-center mb-14">
      <h2 class="text-2xl sm:text-3xl font-bold text-white">Why choose Ank Talks?</h2>
      <p class="mt-3 text-slate-400 text-base max-w-lg mx-auto">
        Everything you need to get expert help — fast, secure, and affordable.
      </p>
    </div>

    <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">

      <?php
      $features = [
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 10l4.553-2.069A1 1 0 0121 8.82v6.361a1 1 0 01-1.447.894L15 14M3 8a2 2 0 012-2h8a2 2 0 012 2v8a2 2 0 01-2 2H5a2 2 0 01-2-2V8z"/>',
          'title' => 'HD Video & Audio Calls',
          'desc'  => 'Crystal-clear WebRTC-powered calls with instant connectivity across any network.'],
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"/>',
          'title' => 'Verified Experts',
          'desc'  => 'Every consultant is reviewed and verified before joining the platform.'],
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8c-1.657 0-3 .895-3 2s1.343 2 3 2 3 .895 3 2-1.343 2-3 2m0-8c1.11 0 2.08.402 2.599 1M12 8V7m0 1v8m0 0v1m0-1c-1.11 0-2.08-.402-2.599-1M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>',
          'title' => 'Pay-per-minute Wallet',
          'desc'  => 'Top up your wallet and pay only for the time you spend with an expert.'],
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 8h2a2 2 0 012 2v6a2 2 0 01-2 2h-2v4l-4-4H9a1.994 1.994 0 01-1.414-.586m0 0L11 14h4a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2v4l.586-.586z"/>',
          'title' => 'Real-time Chat',
          'desc'  => 'Text your expert before, during, or after the call — all in one place.'],
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 18h.01M8 21h8a2 2 0 002-2V5a2 2 0 00-2-2H8a2 2 0 00-2 2v14a2 2 0 002 2z"/>',
          'title' => 'Works on Any Network',
          'desc'  => 'WiFi, 4G, or 5G — smart relay servers keep your call connected everywhere.'],
        ['icon' => '<path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"/>',
          'title' => 'Instant Notifications',
          'desc'  => 'Get notified the moment an expert accepts your call or sends a message.'],
      ];
      foreach ($features as $f): ?>
      <div class="glass rounded-2xl p-5 flex flex-col gap-3">
        <div class="feat-icon">
          <svg class="w-5 h-5" style="color:var(--teal)" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <?= $f['icon'] ?>
          </svg>
        </div>
        <div>
          <div class="font-semibold text-white text-sm mb-1"><?= e($f['title']) ?></div>
          <div class="text-slate-400 text-xs leading-relaxed"><?= e($f['desc']) ?></div>
        </div>
      </div>
      <?php endforeach; ?>

    </div>
  </div>
</section>

<!-- ══════════════════════════════════
     HOW IT WORKS
══════════════════════════════════ -->
<section class="py-20 px-5" style="background:rgba(22,31,48,.5)">
  <div class="max-w-4xl mx-auto">
    <div class="text-center mb-14">
      <h2 class="text-2xl sm:text-3xl font-bold text-white">Get started in 3 steps</h2>
    </div>
    <div class="grid grid-cols-1 sm:grid-cols-3 gap-8 text-center">
      <?php foreach ([
        ['1', 'Download the App', 'Install the Ank Talks APK on your Android device in seconds.'],
        ['2', 'Create an Account', 'Sign up with your phone number or Google account for free.'],
        ['3', 'Connect with Experts', 'Browse verified consultants and start a call instantly.'],
      ] as [$n, $t, $d]): ?>
      <div class="flex flex-col items-center gap-4">
        <div class="step-circle"><?= $n ?></div>
        <div>
          <div class="font-semibold text-white text-sm mb-1.5"><?= e($t) ?></div>
          <div class="text-slate-400 text-xs leading-relaxed"><?= e($d) ?></div>
        </div>
      </div>
      <?php endforeach; ?>
    </div>
  </div>
</section>

<!-- ══════════════════════════════════
     DOWNLOAD CARDS
══════════════════════════════════ -->
<section id="download" class="py-20 px-5">
  <div class="max-w-4xl mx-auto">

    <div class="text-center mb-14">
      <h2 class="text-2xl sm:text-3xl font-bold text-white">Download for Android</h2>
      <p class="mt-3 text-slate-400 text-sm">Choose the app that fits your role</p>
    </div>

    <div class="grid grid-cols-1 sm:grid-cols-2 gap-6">

    <?php foreach ([
      ['client',     'Ank Talks',            'For users',         '#3B82F6', 'Find and consult verified experts on demand.',  $client],
      ['consultant', 'Ank Talks Consultant', 'For experts',       '#14B8A6', 'Accept consultations and earn from your expertise.', $consultant],
    ] as [$app, $title, $tag, $color, $pitch, $info]):
      $has = !empty($info['filename']);
      $url = $has ? dl_url($baseUrl, $subPath, $info['filename']) : '#';
    ?>
    <div class="dl-card flex flex-col">

      <!-- Card top bar -->
      <div class="flex items-center gap-3 p-5 border-b" style="border-color:var(--border)">
        <div class="w-11 h-11 rounded-xl flex items-center justify-center text-white font-bold text-lg flex-shrink-0"
             style="background:<?= $color ?>">
          <?= strtoupper(substr($app, 0, 1)) ?>
        </div>
        <div class="flex-1 min-w-0">
          <div class="font-bold text-white leading-tight"><?= e($title) ?></div>
          <div class="text-xs mt-0.5" style="color:var(--muted)"><?= e($tag) ?></div>
        </div>
        <?php if ($has): ?>
          <span class="text-xs font-semibold px-2.5 py-1 rounded-full"
                style="background:rgba(16,185,129,.12);color:#34D399;border:1px solid rgba(16,185,129,.2)">
            Live
          </span>
        <?php endif; ?>
      </div>

      <div class="p-5 flex flex-col gap-4 flex-1">
        <p class="text-slate-400 text-sm leading-relaxed"><?= e($pitch) ?></p>

        <?php if ($has): ?>
          <!-- Meta chips -->
          <div class="flex flex-wrap gap-2">
            <?php if ($info['version']): ?>
              <span class="text-xs px-2.5 py-1 rounded-lg" style="background:rgba(40,53,72,.8);color:var(--muted)">
                v<?= e($info['version']) ?>
              </span>
            <?php endif; ?>
            <?php if ($info['size']): ?>
              <span class="text-xs px-2.5 py-1 rounded-lg" style="background:rgba(40,53,72,.8);color:var(--muted)">
                <?= e(fmt_bytes($info['size'])) ?>
              </span>
            <?php endif; ?>
            <?php if ($info['uploaded_at']): ?>
              <span class="text-xs px-2.5 py-1 rounded-lg" style="background:rgba(40,53,72,.8);color:var(--muted)">
                <?= e(fmt_date($info['uploaded_at'])) ?>
              </span>
            <?php endif; ?>
          </div>

          <?php if ($info['notes']): ?>
          <div class="rounded-xl p-3.5 text-xs leading-relaxed whitespace-pre-line" style="background:rgba(40,53,72,.4);color:var(--muted)">
            <span class="font-semibold text-slate-300 block mb-1">What's new</span>
            <?= e($info['notes']) ?>
          </div>
          <?php endif; ?>

          <a href="<?= e($url) ?>" download class="btn-teal mt-auto py-3.5 text-sm font-semibold w-full"
             style="border-radius:1rem;padding-top:.875rem;padding-bottom:.875rem">
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                    d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"/>
            </svg>
            Download APK
          </a>

        <?php else: ?>
          <div class="flex-1 flex flex-col items-center justify-center py-10 rounded-xl border-2 border-dashed text-center"
               style="border-color:var(--border)">
            <svg class="w-9 h-9 mb-2" style="color:var(--border)" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"
                    d="M20 7l-8-4-8 4m16 0l-8 4m8-4v10l-8 4m0-10L4 7m8 4v10"/>
            </svg>
            <p class="text-sm" style="color:var(--muted)">Coming soon</p>
          </div>
        <?php endif; ?>
      </div>

    </div>
    <?php endforeach; ?>

    </div>

    <!-- Install note -->
    <div class="mt-8 glass rounded-2xl p-5 flex flex-wrap gap-4 items-start sm:items-center">
      <div class="w-9 h-9 rounded-xl flex items-center justify-center flex-shrink-0"
           style="background:rgba(245,158,11,.12);border:1px solid rgba(245,158,11,.2)">
        <svg class="w-4.5 h-4.5" style="color:#F59E0B;width:1.1rem;height:1.1rem" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>
        </svg>
      </div>
      <div class="text-sm" style="color:var(--muted)">
        <span class="font-semibold text-slate-300">Installing the APK? </span>
        On your Android device, go to <strong class="text-slate-200">Settings → Security</strong> and enable
        <strong class="text-slate-200">Install from unknown sources</strong> before tapping the downloaded file.
      </div>
    </div>
  </div>
</section>

<!-- ══════════════════════════════════
     FOOTER
══════════════════════════════════ -->
<footer class="border-t py-10 px-5 text-center" style="border-color:var(--border)">
  <div class="flex items-center justify-center gap-2 mb-3">
    <div class="w-6 h-6 rounded-md flex items-center justify-center" style="background:var(--teal)">
      <svg style="width:.8rem;height:.8rem" fill="none" stroke="white" viewBox="0 0 24 24">
        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2.5"
              d="M8 10h.01M12 10h.01M16 10h.01M9 16H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-5l-5 4v-4z"/>
      </svg>
    </div>
    <span class="font-bold text-white text-sm">Ank Talks</span>
  </div>
  <p class="text-xs" style="color:var(--muted)">
    &copy; <?= date('Y') ?> Ank Talks. All rights reserved. &nbsp;·&nbsp; Android APK Distribution
  </p>
</footer>

</body>
</html>
