<?php
/**
 * Shared admin layout + helpers. Every admin page:
 *   require __DIR__ . '/_layout.php';   (checks login)
 *   admin_header('Title', 'nav-key');  ...page...  admin_footer();
 */

require_once __DIR__ . '/auth_check.php';
requireAdmin();

date_default_timezone_set('Asia/Kolkata');

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

/** HTML-escape. */
function e($v) {
    return htmlspecialchars((string)$v, ENT_QUOTES, 'UTF-8');
}

function csrf_field() {
    return '<input type="hidden" name="csrf_token" value="' . e($_SESSION['csrf_token']) . '">';
}

/** Stops the request unless it is a POST with a valid CSRF token. */
function require_post_csrf() {
    if ($_SERVER['REQUEST_METHOD'] !== 'POST' || !hash_equals($_SESSION['csrf_token'], $_POST['csrf_token'] ?? '')) {
        flash('Your session expired. Please try again.', 'error');
        header('Location: ' . strtok($_SERVER['REQUEST_URI'], '#'));
        exit;
    }
}

/** One-time message shown on the next page view. */
function flash($message, $type = 'success') {
    $_SESSION['admin_flash'] = ['message' => $message, 'type' => $type];
}

/** Redirect to $_POST['return_to'] if it is a local admin page (e.g. "users.php?q=a"), else $fallback. */
function redirect_back($fallback = 'index.php') {
    $to = (string)($_POST['return_to'] ?? '');
    if (!preg_match('/^[a-z_]+\.php(\?[A-Za-z0-9_=&%.+\-]*)?$/', $to)) {
        $to = $fallback;
    }
    header('Location: ' . $to);
    exit;
}

/** Current page + query, for return_to fields. */
function current_page() {
    $q = $_SERVER['QUERY_STRING'] ?? '';
    return basename($_SERVER['PHP_SELF']) . ($q !== '' ? '?' . $q : '');
}

function ends_with($haystack, $needle) {
    return $needle === '' || substr($haystack, -strlen($needle)) === $needle;
}

function money($v) {
    return '₹' . number_format((float)$v, 2);
}

/** DB times are UTC; show them in IST. */
function fmt_time($utc, $format = 'd M Y, h:i A') {
    if (!$utc) return '—';
    $ts = strtotime($utc . ' UTC');
    return $ts ? date($format, $ts) : '—';
}

function time_ago($utc) {
    if (!$utc) return '—';
    $diff = time() - strtotime($utc . ' UTC');
    if ($diff < 60) return 'just now';
    if ($diff < 3600) return floor($diff / 60) . ' min ago';
    if ($diff < 86400) return floor($diff / 3600) . ' h ago';
    if ($diff < 7 * 86400) return floor($diff / 86400) . ' d ago';
    return fmt_time($utc, 'd M Y');
}

function duration($seconds) {
    $s = (int)$seconds;
    if ($s <= 0) return '—';
    return $s >= 60 ? floor($s / 60) . 'm ' . ($s % 60) . 's' : $s . 's';
}

/** What to show as a user's contact (phone, guest, or email). */
function contact_label($u) {
    if (!empty($u['phone'])) return $u['phone'];
    $email = (string)($u['email'] ?? '');
    if (ends_with($email, '@guest.clarity.app')) return 'Guest';
    if (ends_with($email, '@phone.clarity.app')) return '+' . strstr($email, '@', true);
    return $email;
}

function avatar_html($name, $url = null, $size = 36) {
    $initial = mb_strtoupper(mb_substr(trim((string)$name) ?: '?', 0, 1));
    $style = "width:{$size}px;height:{$size}px";
    if ($url) {
        return '<img src="' . e($url) . '" alt="" loading="lazy" class="rounded-full object-cover bg-slate-100 shrink-0" style="' . $style . '"'
            . ' onerror="this.outerHTML=\'<span class=&quot;rounded-full bg-teal-50 text-teal-800 font-semibold flex items-center justify-center shrink-0&quot; style=&quot;' . $style . '&quot;>' . e($initial) . '</span>\'">';
    }
    return '<span class="rounded-full bg-teal-50 text-teal-800 font-semibold flex items-center justify-center shrink-0" style="' . $style . ';font-size:' . round($size * 0.4) . 'px">' . e($initial) . '</span>';
}

function badge($text, $tone = 'slate') {
    $tones = [
        'slate' => 'bg-slate-100 text-slate-700', 'green' => 'bg-emerald-50 text-emerald-700',
        'amber' => 'bg-amber-50 text-amber-700', 'red' => 'bg-red-50 text-red-700',
        'teal' => 'bg-teal-50 text-teal-800', 'blue' => 'bg-sky-50 text-sky-700',
    ];
    return '<span class="inline-flex items-center px-2 py-0.5 rounded-md text-xs font-medium ' . ($tones[$tone] ?? $tones['slate']) . '">' . e($text) . '</span>';
}

function role_badge($role) {
    if ($role === 'consultant') return badge('Consultant', 'teal');
    if ($role === 'admin') return badge('Admin', 'blue');
    return badge('Client', 'slate');
}

function call_status_badge($status) {
    $map = [
        'ended' => ['Completed', 'green'], 'accepted' => ['In progress', 'blue'], 'ringing' => ['Ringing', 'amber'],
        'pending' => ['Pending', 'amber'], 'missed' => ['Missed', 'red'], 'rejected' => ['Declined', 'red'],
    ];
    [$label, $tone] = $map[$status] ?? [ucfirst((string)$status), 'slate'];
    return badge($label, $tone);
}

/** Simple pager: returns [limit, offset, page]. */
function paginate($perPage = 25) {
    $page = max(1, intval($_GET['page'] ?? 1));
    return [$perPage, ($page - 1) * $perPage, $page];
}

function pager_html($page, $perPage, $total) {
    $pages = max(1, (int)ceil($total / $perPage));
    if ($pages <= 1) return '';
    $q = $_GET;
    $link = function ($p, $label, $disabled) use ($q) {
        $q['page'] = $p;
        $cls = 'px-3 py-1.5 rounded-lg border text-sm ' . ($disabled ? 'border-slate-100 text-slate-300 pointer-events-none' : 'border-slate-200 text-slate-700 hover:bg-slate-50');
        return '<a class="' . $cls . '" href="?' . e(http_build_query($q)) . '">' . $label . '</a>';
    };
    return '<div class="flex items-center justify-between mt-4 text-sm text-slate-500"><span>Page ' . $page . ' of ' . $pages . ' · ' . number_format($total) . ' total</span><div class="flex gap-2">'
        . $link($page - 1, 'Previous', $page <= 1) . $link($page + 1, 'Next', $page >= $pages) . '</div></div>';
}

/** Lucide-style icons (stroke) used in the nav. */
function icon($name, $cls = 'w-5 h-5') {
    $paths = [
        'dashboard' => '<rect x="3" y="3" width="7" height="9" rx="1"/><rect x="14" y="3" width="7" height="5" rx="1"/><rect x="14" y="12" width="7" height="9" rx="1"/><rect x="3" y="16" width="7" height="5" rx="1"/>',
        'users' => '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
        'consultant' => '<path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/><path d="m16 11 2 2 4-4"/>',
        'chat' => '<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>',
        'thread' => '<path d="M14 9a2 2 0 0 1-2 2H6l-4 4V4a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2z"/><path d="M18 9h2a2 2 0 0 1 2 2v11l-4-4h-6a2 2 0 0 1-2-2v-1"/>',
        'video' => '<path d="m22 8-6 4 6 4V8Z"/><rect x="2" y="6" width="14" height="12" rx="2"/>',
        'transcript' => '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><path d="M14 2v6h6"/><path d="M16 13H8"/><path d="M16 17H8"/>',
        'payment' => '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M2 10h20"/>',
        'payout' => '<path d="M12 2v20"/><path d="M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/>',
        'key' => '<circle cx="7.5" cy="15.5" r="5.5"/><path d="m21 2-9.6 9.6"/><path d="m15.5 7.5 3 3L22 7l-3-3"/>',
        'lock' => '<rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
        'logout' => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="m16 17 5-5-5-5"/><path d="M21 12H9"/>',
        'menu' => '<path d="M4 6h16M4 12h16M4 18h16"/>',
    ];
    return '<svg class="' . $cls . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' . ($paths[$name] ?? '') . '</svg>';
}

function admin_header($title, $active = '', $subtitle = '', $actionsHtml = '') {
    $flash = $_SESSION['admin_flash'] ?? null;
    unset($_SESSION['admin_flash']);
    $adminName = $_SESSION['admin_name'] ?? 'Admin';
    $adminEmail = $_SESSION['admin_email'] ?? '';

    $nav = [
        ['Overview', [
            ['index.php', 'dashboard', 'Dashboard', 'dashboard'],
        ]],
        ['People', [
            ['users.php', 'users', 'Users', 'users'],
            ['consultants.php', 'consultant', 'Consultants', 'consultants'],
        ]],
        ['Monitoring', [
            ['threads.php', 'thread', 'Threads', 'threads'],
            ['chats.php', 'chat', 'Chats', 'chats'],
            ['calls.php', 'video', 'Calls', 'calls'],
            ['transcripts.php', 'transcript', 'In-call messages', 'transcripts'],
        ]],
        ['Money', [
            ['payments.php', 'payment', 'Payments', 'payments'],
            ['payouts.php', 'payout', 'Payouts', 'payouts'],
        ]],
        ['Settings', [
            ['settings.php', 'key', 'API keys', 'settings'],
            ['change_password.php', 'lock', 'Change password', 'password'],
        ]],
    ];
    ?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="robots" content="noindex">
    <title><?= e($title) ?> · Ank Talks Admin</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
    <script>
        tailwind.config = { theme: { extend: {
            fontFamily: { sans: ['Inter', 'system-ui', 'sans-serif'] },
            colors: { brand: { 50: '#E6F4F2', 500: '#0F766E', 600: '#0F766E', 700: '#115E59' } }
        } } };
    </script>
    <style>
        [x-cloak] { display: none; }
        .table-row:hover { background: #F8FAFC; }
    </style>
</head>
<body class="bg-slate-50 text-slate-800 antialiased">
<div class="min-h-screen lg:flex">
    <!-- Sidebar -->
    <aside id="sidebar" class="fixed inset-y-0 left-0 z-40 w-64 bg-white border-r border-slate-200 flex flex-col -translate-x-full lg:translate-x-0 lg:static transition-transform">
        <div class="h-16 flex items-center gap-3 px-5 border-b border-slate-100">
            <svg width="32" height="32" viewBox="0 0 1024 1024" aria-hidden="true"><rect width="1024" height="1024" rx="230" fill="#0F766E"/><g transform="translate(512 512) scale(0.92) translate(-512 -512)"><rect x="250" y="300" width="340" height="260" rx="80" fill="#5EEAD4"/><path d="M330 560 L290 610 L410 555Z" fill="#5EEAD4"/><rect x="380" y="380" width="380" height="290" rx="90" fill="#fff"/><path d="M660 670 L730 730 L600 665Z" fill="#fff"/><circle cx="500" cy="525" r="28" fill="#0F766E"/><circle cx="570" cy="525" r="28" fill="#0F766E"/><circle cx="640" cy="525" r="28" fill="#0F766E"/></g></svg>
            <div>
                <div class="font-semibold text-slate-900 leading-tight">Ank Talks</div>
                <div class="text-xs text-slate-500 leading-tight">Admin console</div>
            </div>
        </div>
        <nav class="flex-1 overflow-y-auto px-3 py-4 space-y-5">
            <?php foreach ($nav as [$group, $items]): ?>
                <div>
                    <div class="px-3 mb-1 text-[11px] font-semibold uppercase tracking-wider text-slate-400"><?= e($group) ?></div>
                    <?php foreach ($items as [$href, $ic, $label, $key]): $on = $key === $active; ?>
                        <a href="<?= $href ?>" class="flex items-center gap-3 px-3 py-2 rounded-lg text-sm <?= $on ? 'bg-brand-50 text-brand-700 font-semibold' : 'text-slate-600 hover:bg-slate-50 hover:text-slate-900' ?>">
                            <?= icon($ic, 'w-[18px] h-[18px] ' . ($on ? 'text-brand-600' : 'text-slate-400')) ?>
                            <?= e($label) ?>
                        </a>
                    <?php endforeach; ?>
                </div>
            <?php endforeach; ?>
        </nav>
        <div class="border-t border-slate-100 p-3">
            <div class="flex items-center gap-3 px-2 py-2">
                <?= avatar_html($adminName, null, 32) ?>
                <div class="min-w-0 flex-1">
                    <div class="text-sm font-medium text-slate-900 truncate"><?= e($adminName) ?></div>
                    <div class="text-xs text-slate-500 truncate"><?= e($adminEmail) ?></div>
                </div>
                <a href="logout.php" title="Sign out" class="p-2 rounded-lg text-slate-400 hover:text-red-600 hover:bg-red-50"><?= icon('logout', 'w-4 h-4') ?></a>
            </div>
        </div>
    </aside>
    <div id="backdrop" class="fixed inset-0 z-30 bg-slate-900/30 hidden lg:hidden" onclick="toggleNav()"></div>

    <!-- Main -->
    <div class="flex-1 min-w-0">
        <header class="h-16 bg-white border-b border-slate-200 flex items-center gap-3 px-4 lg:px-8 sticky top-0 z-20">
            <button class="lg:hidden p-2 -ml-2 rounded-lg text-slate-500 hover:bg-slate-100" onclick="toggleNav()" aria-label="Menu"><?= icon('menu') ?></button>
            <div class="min-w-0 flex-1">
                <h1 class="text-lg font-semibold text-slate-900 truncate"><?= e($title) ?></h1>
                <?php if ($subtitle): ?><p class="text-xs text-slate-500 truncate"><?= e($subtitle) ?></p><?php endif; ?>
            </div>
            <div class="flex items-center gap-2"><?= $actionsHtml ?></div>
        </header>
        <main class="p-4 lg:p-8 max-w-7xl">
            <?php if ($flash): ?>
                <div class="mb-6 px-4 py-3 rounded-xl border text-sm <?= $flash['type'] === 'error' ? 'bg-red-50 border-red-200 text-red-800' : 'bg-emerald-50 border-emerald-200 text-emerald-800' ?>">
                    <?= e($flash['message']) ?>
                </div>
            <?php endif; ?>
<?php
}

function admin_footer() {
    ?>
        </main>
    </div>
</div>
<script>
    function toggleNav() {
        document.getElementById('sidebar').classList.toggle('-translate-x-full');
        document.getElementById('backdrop').classList.toggle('hidden');
    }
    // Confirm dangerous actions: <form data-confirm="...">
    document.querySelectorAll('form[data-confirm]').forEach(f => f.addEventListener('submit', ev => {
        if (!confirm(f.dataset.confirm)) ev.preventDefault();
    }));
</script>
</body>
</html>
<?php
}

/** Card wrapper helpers. */
function card_open($title = '', $right = '', $pad = true) {
    echo '<section class="bg-white border border-slate-200 rounded-xl">';
    if ($title || $right) {
        echo '<div class="flex items-center justify-between gap-3 px-5 py-4 border-b border-slate-100"><h2 class="font-semibold text-slate-900">' . e($title) . '</h2><div class="flex items-center gap-2">' . $right . '</div></div>';
    }
    echo $pad ? '<div class="p-5">' : '<div>';
}

function card_close() {
    echo '</div></section>';
}

function stat_card($label, $value, $hint = '', $href = '') {
    $inner = '<div class="text-sm text-slate-500">' . e($label) . '</div><div class="mt-1 text-2xl font-semibold text-slate-900">' . e($value) . '</div>'
        . ($hint ? '<div class="mt-1 text-xs text-slate-500">' . e($hint) . '</div>' : '');
    $cls = 'block bg-white border border-slate-200 rounded-xl p-5' . ($href ? ' hover:border-brand-500 transition-colors' : '');
    return $href ? '<a href="' . e($href) . '" class="' . $cls . '">' . $inner . '</a>' : '<div class="' . $cls . '">' . $inner . '</div>';
}

$conn = getAdminDb();
if (!$conn) {
    http_response_code(500);
    exit('Database connection unavailable.');
}
