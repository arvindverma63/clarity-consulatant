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

/**
 * Stream an XLS (HTML-table) export and exit.
 * Usage: xls_export('payments-2024.xls', ['Col A','Col B'], $rows, fn($r)=>[$r['a'],$r['b']]);
 */
function xls_export(string $filename, array $headers, array $rows, callable $mapper): never {
    header('Content-Type: application/vnd.ms-excel; charset=utf-8');
    header('Content-Disposition: attachment; filename="' . addslashes($filename) . '"');
    header('Cache-Control: max-age=0');
    echo "\xEF\xBB\xBF"; // UTF-8 BOM so Excel reads ₹ correctly
    echo '<html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel">';
    echo '<head><meta charset="UTF-8"></head><body>';
    echo '<table border="1">';
    echo '<tr>';
    foreach ($headers as $h) echo '<th style="background:#E2E8F0;font-weight:bold">' . htmlspecialchars($h, ENT_QUOTES) . '</th>';
    echo '</tr>';
    foreach ($rows as $r) {
        $cols = $mapper($r);
        echo '<tr>';
        foreach ($cols as $c) echo '<td>' . htmlspecialchars((string)$c, ENT_QUOTES) . '</td>';
        echo '</tr>';
    }
    echo '</table></body></html>';
    exit;
}

/** Render a small "Export XLS" button for use inside filter forms. */
function xls_button(): string {
    return '<a href="?' . e(http_build_query(array_merge($_GET, ['export' => 'xls']))) . '"
       class="inline-flex items-center gap-1.5 px-3 py-2 rounded-lg border border-slate-200 bg-white text-sm text-slate-600 hover:bg-slate-50 font-medium whitespace-nowrap">'
     . icon('download', 'w-4 h-4') . ' Export XLS</a>';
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

/** Name of a user, for "Showing X's calls" chips. */
function admin_user_name($conn, $userId) {
    $s = $conn->prepare("SELECT name FROM users WHERE id = :id");
    $s->execute([':id' => intval($userId)]);
    $name = $s->fetchColumn();
    return $name !== false ? (string)$name : 'User #' . intval($userId);
}

/** Bar shown when a list is limited to one user, with a link back to everyone. */
function filter_chip_html($userName, $clearHref) {
    if ($userName === null) return '';
    return '<div class="flex items-center gap-2 px-5 py-2.5 bg-brand-50 border-b border-brand-100 text-sm text-brand-700">'
        . 'Showing only <span class="font-semibold">' . e($userName) . '</span>'
        . '<a href="' . e($clearHref) . '" class="ml-auto inline-flex items-center gap-1 font-medium hover:underline">' . icon('close', 'w-3.5 h-3.5') . 'Show everyone</a></div>';
}

/** Rows-per-page choices offered under every list. */
const PER_PAGE_OPTIONS = [10, 25, 50, 100];

/**
 * Reads ?page= and ?per= (one of PER_PAGE_OPTIONS, else $perPage).
 * Returns [limit, offset, page].
 */
function paginate($perPage = 25) {
    $per = intval($_GET['per'] ?? 0);
    if (in_array($per, PER_PAGE_OPTIONS, true)) $perPage = $per;
    $page = max(1, intval($_GET['page'] ?? 1));
    return [$perPage, ($page - 1) * $perPage, $page];
}

/** Page numbers to show: always first and last, the current page and its neighbours, '…' between gaps. */
function pager_pages($page, $pages) {
    $keep = [1, $pages];
    for ($p = $page - 1; $p <= $page + 1; $p++) {
        if ($p >= 1 && $p <= $pages) $keep[] = $p;
    }
    $keep = array_values(array_unique($keep));
    sort($keep);
    $out = [];
    $prev = 0;
    foreach ($keep as $p) {
        if ($prev && $p - $prev === 2) $out[] = $prev + 1;   // a single hidden page: just show it
        elseif ($prev && $p - $prev > 2) $out[] = '…';
        $out[] = $p;
        $prev = $p;
    }
    return $out;
}

/**
 * Footer for a paged list: "Showing 26–50 of 312", rows-per-page, and numbered pages.
 * Keeps every other query parameter (search, filters) in the links.
 * Pass $card = true when it sits inside a card (no top margin, a top border instead).
 */
function pager_html($page, $perPage, $total, $card = false) {
    if ($total <= 0) return '';
    $pages = max(1, (int)ceil($total / $perPage));
    $page = min($page, $pages);
    $from = ($page - 1) * $perPage + 1;
    $to = min($total, $page * $perPage);
    $q = $_GET;
    $url = function ($p) use ($q) {
        $q['page'] = $p;
        return '?' . e(http_build_query($q));
    };
    $btn = 'inline-flex items-center justify-center min-w-[2.25rem] h-9 px-2 rounded-lg text-sm';

    $nav = '';
    $nav .= $page > 1
        ? '<a href="' . $url($page - 1) . '" class="' . $btn . ' text-slate-600 hover:bg-slate-100" aria-label="Previous page">' . icon('chevron-left', 'w-4 h-4') . '</a>'
        : '<span class="' . $btn . ' text-slate-300" aria-hidden="true">' . icon('chevron-left', 'w-4 h-4') . '</span>';
    foreach (pager_pages($page, $pages) as $p) {
        if ($p === '…') {
            $nav .= '<span class="' . $btn . ' text-slate-400">…</span>';
        } elseif ($p === $page) {
            $nav .= '<span class="' . $btn . ' bg-brand-600 text-white font-semibold" aria-current="page">' . $p . '</span>';
        } else {
            $nav .= '<a href="' . $url($p) . '" class="' . $btn . ' text-slate-700 hover:bg-slate-100">' . $p . '</a>';
        }
    }
    $nav .= $page < $pages
        ? '<a href="' . $url($page + 1) . '" class="' . $btn . ' text-slate-600 hover:bg-slate-100" aria-label="Next page">' . icon('chevron-right', 'w-4 h-4') . '</a>'
        : '<span class="' . $btn . ' text-slate-300" aria-hidden="true">' . icon('chevron-right', 'w-4 h-4') . '</span>';

    // Rows per page: changing it goes back to page 1 with the other filters kept.
    $keep = '';
    foreach ($q as $k => $v) {
        if ($k === 'page' || $k === 'per' || is_array($v)) continue;
        $keep .= '<input type="hidden" name="' . e($k) . '" value="' . e($v) . '">';
    }
    $options = '';
    foreach (PER_PAGE_OPTIONS as $n) {
        $options .= '<option value="' . $n . '"' . ($n === $perPage ? ' selected' : '') . '>' . $n . '</option>';
    }
    $perForm = '<form method="get" class="flex items-center gap-2">' . $keep
        . '<label class="text-slate-500" for="per-page">Rows</label>'
        . '<select id="per-page" name="per" onchange="this.form.submit()" class="h-9 pl-2 pr-7 rounded-lg border border-slate-200 bg-white text-sm text-slate-700">' . $options . '</select>'
        . '<noscript><button class="text-brand-600">Apply</button></noscript></form>';

    $wrap = $card ? 'px-5 py-3 border-t border-slate-100' : 'mt-4';
    return '<div class="flex flex-wrap items-center justify-between gap-3 text-sm ' . $wrap . '">'
        . '<div class="flex items-center gap-4 text-slate-500"><span>Showing <span class="font-medium text-slate-700">' . number_format($from) . '–' . number_format($to)
        . '</span> of <span class="font-medium text-slate-700">' . number_format($total) . '</span></span>' . $perForm . '</div>'
        . ($pages > 1 ? '<nav class="flex items-center gap-1" aria-label="Pagination">' . $nav . '</nav>' : '') . '</div>';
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
        'pricing' => '<path d="M12 2H2v10l9.29 9.29c.94.94 2.48.94 3.42 0l6.58-6.58c.94-.94.94-2.48 0-3.42L12 2Z"/><circle cx="7" cy="7" r="1.5"/>',
        'payout' => '<path d="M12 2v20"/><path d="M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/>',
        'key' => '<circle cx="7.5" cy="15.5" r="5.5"/><path d="m21 2-9.6 9.6"/><path d="m15.5 7.5 3 3L22 7l-3-3"/>',
        'lock' => '<rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
        'shield' => '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>',
        'logout' => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="m16 17 5-5-5-5"/><path d="M21 12H9"/>',
        'menu' => '<path d="M4 6h16M4 12h16M4 18h16"/>',
        'chevron-left' => '<path d="m15 18-6-6 6-6"/>',
        'chevron-right' => '<path d="m9 18 6-6-6-6"/>',
        'sidebar' => '<rect x="3" y="3" width="18" height="18" rx="2"/><path d="M9 3v18"/>',
        'close'    => '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
        'download' => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/>',
        'upload'   => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/>',
        'link'     => '<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/>',
        'check'    => '<polyline points="20 6 9 17 4 12"/>',
        'trash'    => '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/>',
        'package'  => '<line x1="16.5" y1="9.4" x2="7.5" y2="4.21"/><path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"/><polyline points="3.27 6.96 12 12.01 20.73 6.96"/><line x1="12" y1="22.08" x2="12" y2="12"/>',
        'camera'   => '<path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z"/><circle cx="12" cy="13" r="4"/>',
        'phone'    => '<path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07A19.5 19.5 0 0 1 4.11 10 19.79 19.79 0 0 1 1.07 1.4 2 2 0 0 1 3.07.01h3a2 2 0 0 1 2 1.72c.127.96.361 1.903.7 2.81a2 2 0 0 1-.45 2.11L7.09 7.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45c.907.339 1.85.573 2.81.7A2 2 0 0 1 21 16.92z"/>',
    ];
    return '<svg class="' . $cls . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' . ($paths[$name] ?? '') . '</svg>';
}

/** Numbers shown next to menu items: pending payouts and live calls. Missing tables count as 0. */
function admin_nav_counts() {
    $conn = getAdminDb();
    $counts = ['payouts' => 0, 'calls' => 0, 'moderation' => 0, 'consultants' => 0, 'expert_requests' => 0];
    if (!$conn) return $counts;
    try {
        $counts['payouts'] = (int)$conn->query("SELECT COUNT(*) FROM payout_requests WHERE status = 'pending'")->fetchColumn();
    } catch (Throwable $e) {}
    try {
        $counts['calls'] = (int)$conn->query("SELECT COUNT(*) FROM call_sessions WHERE status IN ('ringing','accepted')")->fetchColumn();
    } catch (Throwable $e) {}
    try {
        $counts['moderation'] = (int)$conn->query("SELECT COUNT(*) FROM moderation_reports WHERE status = 'pending'")->fetchColumn();
    } catch (Throwable $e) {}
    try {
        $counts['consultants'] = (int)$conn->query("SELECT COUNT(*) FROM consultant_applications WHERE status = 'pending'")->fetchColumn();
    } catch (Throwable $e) {}
    try {
        $counts['expert_requests'] = (int)$conn->query("SELECT COUNT(*) FROM expert_requests WHERE status = 'new'")->fetchColumn();
    } catch (Throwable $e) {}
    return $counts;
}

function admin_header($title, $active = '', $subtitle = '', $actionsHtml = '') {
    $flash = $_SESSION['admin_flash'] ?? null;
    unset($_SESSION['admin_flash']);
    $adminName = $_SESSION['admin_name'] ?? 'Admin';
    $adminEmail = $_SESSION['admin_email'] ?? '';
    $counts = admin_nav_counts();

    // [href, icon, label, key, count key]
    $nav = [
        ['Overview', [
            ['index.php', 'dashboard', 'Dashboard', 'dashboard', null],
            ['expert_requests.php', 'phone', 'Expert Requests', 'expert_requests', 'expert_requests'],
        ]],
        ['People', [
            ['users.php', 'users', 'Users', 'users', null],
            ['consultants.php', 'consultant', 'Consultants', 'consultants', 'consultants'],
        ]],
        ['Monitoring', [
            ['threads.php', 'thread', 'Threads', 'threads', null],
            ['chats.php', 'chat', 'Chats', 'chats', null],
            ['calls.php', 'video', 'Calls', 'calls', 'calls'],
            ['transcripts.php', 'transcript', 'In-call messages', 'transcripts', null],
            ['moderation.php', 'shield', 'Trust & Moderation', 'moderation', 'moderation'],
            ['call_screenshots.php', 'camera', 'Call Screenshots', 'call_screenshots', null],
        ]],
        ['Money', [
            ['payments.php', 'payment', 'Payments', 'payments', null],
            ['pricing.php', 'pricing', 'Pricing & Packages', 'pricing', null],
            ['payouts.php', 'payout', 'Payouts', 'payouts', 'payouts'],
        ]],
        ['Settings', [
            ['settings.php', 'key', 'API keys', 'settings', null],
            ['change_password.php', 'lock', 'Change password', 'password', null],
            ['apk.php', 'package', 'APK Distribution', 'apk', null],
        ]],
    ];
    $section = '';
    foreach ($nav as [$group, $items]) {
        foreach ($items as $item) {
            if ($item[3] === $active) $section = $group;
        }
    }
    ?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="robots" content="noindex">
    <title><?= e($title) ?> · Ank Talks Admin</title>
    <script>
        // Apply the saved sidebar width before the page draws, so it doesn't jump.
        try { if (localStorage.getItem('admin_sidebar') === 'collapsed') document.documentElement.classList.add('sb-collapsed'); } catch (e) {}
    </script>
    <script src="https://cdn.tailwindcss.com"></script>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
    <script>
        tailwind.config = { theme: { extend: {
            fontFamily: { sans: ['Inter', 'system-ui', 'sans-serif'] },
            colors: { brand: { 50: '#E6F4F2', 100: '#CCEAE6', 500: '#0F766E', 600: '#0F766E', 700: '#115E59' } }
        } } };
    </script>
    <style>
        .table-row:hover { background: #F8FAFC; }
        #sidebar { width: 16rem; }
        #sidebar nav::-webkit-scrollbar { width: 6px; }
        #sidebar nav::-webkit-scrollbar-thumb { background: rgba(255,255,255,.12); border-radius: 3px; }
        @media (min-width: 1024px) {
            .sb-collapsed #sidebar { width: 4.5rem; }
            .sb-collapsed #sidebar .sb-label, .sb-collapsed #sidebar .sb-group, .sb-collapsed #sidebar .sb-brand-text,
            .sb-collapsed #sidebar .sb-admin-text { display: none; }
            .sb-collapsed #sidebar .sb-item { justify-content: center; padding-left: 0; padding-right: 0; }
            .sb-collapsed #sidebar .sb-count { position: absolute; top: 2px; right: 6px; min-width: 1.1rem; height: 1.1rem; font-size: 10px; padding: 0 4px; }
            .sb-collapsed #sidebar .sb-admin { flex-direction: column; }
            .sb-collapsed .sb-collapse-icon { transform: scaleX(-1); }
        }
    </style>
</head>
<body class="bg-slate-50 text-slate-800 antialiased">
<a href="#main" class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-50 focus:bg-white focus:px-3 focus:py-2 focus:rounded-lg focus:shadow">Skip to content</a>
<div class="min-h-screen lg:flex">
    <!-- Sidebar -->
    <aside id="sidebar" class="fixed inset-y-0 left-0 z-40 bg-slate-900 text-slate-300 flex flex-col -translate-x-full lg:translate-x-0 lg:sticky lg:top-0 lg:h-screen shrink-0 transition-[transform,width] duration-200" aria-label="Admin menu">
        <div class="h-16 flex items-center gap-3 px-4 border-b border-white/10 shrink-0">
            <svg width="34" height="34" viewBox="0 0 1024 1024" aria-hidden="true" class="shrink-0"><rect width="1024" height="1024" rx="230" fill="#0F766E"/><g transform="translate(512 512) scale(0.92) translate(-512 -512)"><rect x="250" y="300" width="340" height="260" rx="80" fill="#5EEAD4"/><path d="M330 560 L290 610 L410 555Z" fill="#5EEAD4"/><rect x="380" y="380" width="380" height="290" rx="90" fill="#fff"/><path d="M660 670 L730 730 L600 665Z" fill="#fff"/><circle cx="500" cy="525" r="28" fill="#0F766E"/><circle cx="570" cy="525" r="28" fill="#0F766E"/><circle cx="640" cy="525" r="28" fill="#0F766E"/></g></svg>
            <div class="sb-brand-text min-w-0 flex-1">
                <div class="font-semibold text-white leading-tight">Ank Talks</div>
                <div class="text-[11px] text-slate-400 leading-tight">Admin console</div>
            </div>
            <button class="lg:hidden p-2 -mr-2 rounded-lg text-slate-400 hover:text-white hover:bg-white/10" onclick="toggleNav()" aria-label="Close menu"><?= icon('close') ?></button>
        </div>

        <nav class="flex-1 overflow-y-auto px-3 py-4 space-y-6">
            <?php foreach ($nav as [$group, $items]): ?>
                <div>
                    <div class="sb-group px-3 mb-2 text-[11px] font-semibold uppercase tracking-wider text-slate-500"><?= e($group) ?></div>
                    <div class="space-y-0.5">
                    <?php foreach ($items as [$href, $ic, $label, $key, $countKey]):
                        $on = $key === $active;
                        $count = $countKey ? ($counts[$countKey] ?? 0) : 0; ?>
                        <a href="<?= $href ?>" title="<?= e($label) ?>" <?= $on ? 'aria-current="page"' : '' ?>
                           class="sb-item relative flex items-center gap-3 px-3 py-2 rounded-lg text-sm transition-colors <?= $on ? 'bg-white/10 text-white font-medium' : 'text-slate-300 hover:bg-white/5 hover:text-white' ?>">
                            <?php if ($on): ?><span class="absolute left-0 top-1.5 bottom-1.5 w-[3px] rounded-r bg-teal-400" aria-hidden="true"></span><?php endif; ?>
                            <?= icon($ic, 'w-[18px] h-[18px] shrink-0 ' . ($on ? 'text-teal-300' : 'text-slate-400')) ?>
                            <span class="sb-label flex-1 truncate"><?= e($label) ?></span>
                            <?php if ($count > 0): ?>
                                <span class="sb-count inline-flex items-center justify-center min-w-[1.25rem] h-5 px-1.5 rounded-full text-[11px] font-semibold <?= $countKey === 'calls' ? 'bg-emerald-500 text-white' : 'bg-amber-400 text-slate-900' ?>"
                                      title="<?= $countKey === 'calls' ? $count . ' live now' : $count . ' waiting' ?>"><?= $count > 99 ? '99+' : $count ?></span>
                            <?php endif; ?>
                        </a>
                    <?php endforeach; ?>
                    </div>
                </div>
            <?php endforeach; ?>
        </nav>

        <div class="border-t border-white/10 p-3 shrink-0">
            <div class="sb-admin flex items-center gap-3 px-2 py-2 rounded-lg">
                <?= avatar_html($adminName, null, 34) ?>
                <div class="sb-admin-text min-w-0 flex-1">
                    <div class="text-sm font-medium text-white truncate"><?= e($adminName) ?></div>
                    <div class="text-xs text-slate-400 truncate"><?= e($adminEmail) ?></div>
                </div>
                <a href="logout.php" title="Sign out" aria-label="Sign out" class="p-2 rounded-lg text-slate-400 hover:text-red-300 hover:bg-white/10"><?= icon('logout', 'w-4 h-4') ?></a>
            </div>
        </div>
    </aside>
    <div id="backdrop" class="fixed inset-0 z-30 bg-slate-900/50 hidden lg:hidden" onclick="toggleNav()"></div>

    <!-- Main -->
    <div class="flex-1 min-w-0 flex flex-col">
        <header class="h-16 bg-white/90 backdrop-blur border-b border-slate-200 flex items-center gap-3 px-4 lg:px-8 sticky top-0 z-20">
            <button class="lg:hidden p-2 -ml-2 rounded-lg text-slate-500 hover:bg-slate-100" onclick="toggleNav()" aria-label="Open menu"><?= icon('menu') ?></button>
            <button class="hidden lg:inline-flex p-2 -ml-2 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-100" onclick="toggleCollapse()" aria-label="Collapse or expand the menu" title="Collapse or expand the menu"><?= icon('sidebar', 'sb-collapse-icon w-5 h-5') ?></button>
            <div class="min-w-0 flex-1">
                <?php if ($section && $section !== 'Overview'): ?>
                    <div class="text-[11px] font-medium uppercase tracking-wider text-slate-400 leading-none mb-1"><?= e($section) ?></div>
                <?php endif; ?>
                <div class="flex items-baseline gap-3 min-w-0">
                    <h1 class="text-lg font-semibold text-slate-900 truncate leading-tight"><?= e($title) ?></h1>
                    <?php if ($subtitle): ?><p class="hidden sm:block text-sm text-slate-500 truncate"><?= e($subtitle) ?></p><?php endif; ?>
                </div>
            </div>
            <div class="flex items-center gap-2 shrink-0"><?= $actionsHtml ?></div>
        </header>
        <main id="main" class="flex-1 w-full max-w-7xl mx-auto p-4 lg:p-8">
            <?php if ($flash): ?>
                <div role="status" class="mb-6 flex items-start gap-3 px-4 py-3 rounded-xl border text-sm <?= $flash['type'] === 'error' ? 'bg-red-50 border-red-200 text-red-800' : 'bg-emerald-50 border-emerald-200 text-emerald-800' ?>">
                    <span class="flex-1"><?= e($flash['message']) ?></span>
                    <button type="button" onclick="this.parentElement.remove()" class="opacity-60 hover:opacity-100" aria-label="Dismiss"><?= icon('close', 'w-4 h-4') ?></button>
                </div>
            <?php endif; ?>
<?php
}

function admin_footer() {
    ?>
        </main>
        <footer class="px-4 lg:px-8 py-4 text-xs text-slate-400 border-t border-slate-200 bg-white">
            Ank Talks admin · times shown in IST
        </footer>
    </div>
</div>
<script>
    function toggleNav() {
        document.getElementById('sidebar').classList.toggle('-translate-x-full');
        document.getElementById('backdrop').classList.toggle('hidden');
    }
    function toggleCollapse() {
        const collapsed = document.documentElement.classList.toggle('sb-collapsed');
        try { localStorage.setItem('admin_sidebar', collapsed ? 'collapsed' : 'open'); } catch (e) {}
    }
    document.addEventListener('keydown', ev => {
        if (ev.key === 'Escape' && !document.getElementById('backdrop').classList.contains('hidden')) toggleNav();
    });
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
