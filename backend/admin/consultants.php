<?php
/**
 * Admin › Consultants
 * Card-grid listing + professional form + pending application review.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/phone_auth_helper.php';
require_once __DIR__ . '/../helpers/google_auth_helper.php';

PhoneAuthHelper::ensurePhoneColumn($conn);
GoogleAuthHelper::ensureColumn($conn);

// Ensure consultant_applications table
try {
    $conn->exec("CREATE TABLE IF NOT EXISTS consultant_applications (
        id               INT AUTO_INCREMENT PRIMARY KEY,
        name             VARCHAR(150) NOT NULL,
        email            VARCHAR(200) NOT NULL,
        phone            VARCHAR(15)  NOT NULL,
        aadhar_number    VARCHAR(16),
        title            VARCHAR(200),
        category         VARCHAR(100),
        bio              TEXT,
        hourly_rate      DECIMAL(10,2) NOT NULL DEFAULT 50,
        experience_years INT NOT NULL DEFAULT 0,
        languages        VARCHAR(255),
        selfie_path      VARCHAR(255),
        status           VARCHAR(20) NOT NULL DEFAULT 'pending',
        admin_note       TEXT,
        submitted_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        reviewed_at      DATETIME,
        user_id          INT,
        INDEX idx_phone  (phone),
        INDEX idx_status (status)
    )");
} catch (Throwable $e) {}

// Determine base URL for image display
$baseUrl = (isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] === 'on' ? 'https' : 'http')
         . '://' . ($_SERVER['HTTP_HOST'] ?? 'localhost');
$scriptDir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_FILENAME'] ?? ''));
$docRoot   = str_replace('\\', '/', $_SERVER['DOCUMENT_ROOT'] ?? '');
$subPath   = '';
if ($docRoot && strpos($scriptDir, $docRoot) === 0) {
    $subPath = rtrim(str_replace($docRoot, '', dirname(dirname($scriptDir))), '/');
}

function phoneTaken($conn, $phone, $exceptId = 0) {
    $s = $conn->prepare("SELECT id FROM users WHERE phone = :p AND id <> :id LIMIT 1");
    $s->execute([':p' => $phone, ':id' => $exceptId]);
    return (bool)$s->fetchColumn();
}

$CATEGORIES = ['Technology','Healthcare','Legal','Finance','Career','Business','Education','Fitness','Astrology','Other'];

// ── POST handlers ────────────────────────────────────────────────────────────
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $action = $_POST['action'] ?? '';
    try {
        // ── Link Google ──────────────────────────────────────────────────────
        if ($action === 'set_google') {
            $id    = intval($_POST['id'] ?? 0);
            $gmail = strtolower(trim($_POST['google_email'] ?? ''));
            if ($gmail !== '' && !filter_var($gmail, FILTER_VALIDATE_EMAIL)) throw new InvalidArgumentException('Enter a valid Google email address.');
            if ($gmail !== '') {
                $s = $conn->prepare("SELECT id FROM users WHERE (LOWER(google_email) = :g OR LOWER(email) = :g2) AND id <> :id LIMIT 1");
                $s->execute([':g' => $gmail, ':g2' => $gmail, ':id' => $id]);
                if ($s->fetchColumn()) throw new InvalidArgumentException("$gmail is already used by another account.");
            }
            $conn->prepare("UPDATE users SET google_email = :g WHERE id = :id AND role = 'consultant'")
                 ->execute([':g' => $gmail !== '' ? $gmail : null, ':id' => $id]);
            flash($gmail !== '' ? "Linked $gmail." : 'Google sign-in removed.');

        // ── Link phone ───────────────────────────────────────────────────────
        } elseif ($action === 'set_phone') {
            $id  = intval($_POST['id'] ?? 0);
            $raw = trim($_POST['phone'] ?? '');
            $phone = $raw === '' ? null : PhoneAuthHelper::normalizePhone($raw);
            if ($raw !== '' && !$phone) throw new InvalidArgumentException('Enter a valid mobile number.');
            if ($phone && phoneTaken($conn, $phone, $id)) throw new InvalidArgumentException("$phone is already linked to another account.");
            $conn->prepare("UPDATE users SET phone = :p WHERE id = :id AND role = 'consultant'")->execute([':p' => $phone, ':id' => $id]);
            flash($phone ? "Linked $phone." : 'Sign-in number removed.');

        // ── Add consultant directly ──────────────────────────────────────────
        } elseif ($action === 'add') {
            $name     = trim($_POST['name'] ?? '');
            $email    = strtolower(trim($_POST['email'] ?? ''));
            $title    = trim($_POST['title'] ?? '');
            $category = trim($_POST['category'] ?? '');
            $bio      = trim($_POST['bio'] ?? '');
            $rate     = floatval($_POST['hourly_rate'] ?? 0);
            $exp      = intval($_POST['experience_years'] ?? 0);
            $langs    = trim($_POST['languages'] ?? '');
            $phone    = PhoneAuthHelper::normalizePhone($_POST['phone'] ?? '');

            if ($name === '' || !$phone || $rate <= 0)
                throw new InvalidArgumentException('Name, mobile number and hourly rate are required.');
            if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL))
                throw new InvalidArgumentException('Enter a valid email address.');
            if (phoneTaken($conn, $phone))
                throw new InvalidArgumentException("$phone is already linked to another account.");

            $autoEmail = $email !== '' ? $email : 'c' . ltrim($phone, '+') . '@consultant.clarity.app';

            // Handle avatar upload
            $avatarUrl = null;
            if (isset($_FILES['avatar']) && $_FILES['avatar']['error'] === UPLOAD_ERR_OK) {
                $ext = strtolower(pathinfo($_FILES['avatar']['name'], PATHINFO_EXTENSION));
                if (in_array($ext, ['jpg','jpeg','png','webp'], true)) {
                    $dir = __DIR__ . '/../uploads/avatars/';
                    if (!is_dir($dir)) mkdir($dir, 0755, true);
                    $fn = uniqid('av_', true) . '.' . $ext;
                    if (move_uploaded_file($_FILES['avatar']['tmp_name'], $dir . $fn)) {
                        $avatarUrl = 'uploads/avatars/' . $fn;
                    }
                }
            }

            $conn->prepare("INSERT INTO users
                (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online, phone, avatar)
                VALUES (:n, :e, :h, 'consultant', :t, :c, :b, :r, 0, 0, 0, :p, :av)
            ")->execute([
                ':n' => $name, ':e' => $autoEmail,
                ':h' => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
                ':t' => $title, ':c' => $category, ':b' => $bio,
                ':r' => $rate, ':p' => $phone, ':av' => $avatarUrl,
            ]);

            // Also add experience & languages if column exists (try)
            try {
                $newId = $conn->lastInsertId();
                $conn->exec("ALTER TABLE users ADD COLUMN experience_years INT NOT NULL DEFAULT 0");
            } catch (Throwable $e) {}
            try {
                $conn->exec("ALTER TABLE users ADD COLUMN languages VARCHAR(255)");
            } catch (Throwable $e) {}
            try {
                $newId = $conn->lastInsertId();
                $conn->prepare("UPDATE users SET experience_years = :x, languages = :l WHERE id = :id")
                     ->execute([':x' => $exp, ':l' => $langs, ':id' => $newId]);
            } catch (Throwable $e) {}

            flash("Added $name. They can sign in to the Expert app with $phone.");

        // ── Approve application ──────────────────────────────────────────────
        } elseif ($action === 'approve_application') {
            $appId = intval($_POST['app_id'] ?? 0);
            $app = $conn->prepare("SELECT * FROM consultant_applications WHERE id = :id AND status = 'pending' LIMIT 1");
            $app->execute([':id' => $appId]);
            $a = $app->fetch();
            if (!$a) throw new InvalidArgumentException('Application not found or already reviewed.');

            $phone = PhoneAuthHelper::normalizePhone($a['phone']);
            if (!$phone) $phone = '+91' . $a['phone'];

            if (phoneTaken($conn, $phone)) {
                // Phone already registered — just update app status
                $conn->prepare("UPDATE consultant_applications SET status = 'approved', reviewed_at = NOW() WHERE id = :id")
                     ->execute([':id' => $appId]);
                flash("Phone already registered. Application marked approved.");
            } else {
                $autoEmail = $a['email'] !== '' ? $a['email'] : 'c' . ltrim($phone, '+') . '@consultant.clarity.app';

                // Build selfie URL as avatar
                $avatarUrl = null;
                if ($a['selfie_path']) {
                    $avatarUrl = $baseUrl . $subPath . '/' . ltrim($a['selfie_path'], '/');
                }

                $conn->prepare("INSERT INTO users
                    (name, email, password_hash, role, title, category, bio, hourly_rate, rating, reviews_count, is_online, phone, avatar)
                    VALUES (:n, :e, :h, 'consultant', :t, :c, :b, :r, 0, 0, 0, :p, :av)
                ")->execute([
                    ':n'  => $a['name'], ':e' => $autoEmail,
                    ':h'  => password_hash(bin2hex(random_bytes(32)), PASSWORD_BCRYPT),
                    ':t'  => $a['title'], ':c' => $a['category'], ':b' => $a['bio'],
                    ':r'  => $a['hourly_rate'], ':p' => $phone,
                    ':av' => $avatarUrl,
                ]);
                $userId = $conn->lastInsertId();

                $conn->prepare("UPDATE consultant_applications SET status = 'approved', reviewed_at = NOW(), user_id = :uid WHERE id = :id")
                     ->execute([':uid' => $userId, ':id' => $appId]);
                flash("Approved {$a['name']} — they can now sign in to the Expert app.");
            }

        // ── Reject application ───────────────────────────────────────────────
        } elseif ($action === 'reject_application') {
            $appId = intval($_POST['app_id'] ?? 0);
            $note  = trim($_POST['admin_note'] ?? '');
            $conn->prepare("UPDATE consultant_applications SET status = 'rejected', admin_note = :n, reviewed_at = NOW() WHERE id = :id AND status = 'pending'")
                 ->execute([':n' => $note, ':id' => $appId]);
            flash('Application rejected.');
        }
    } catch (InvalidArgumentException $e) {
        flash($e->getMessage(), 'error');
    } catch (PDOException $e) {
        flash('Database error: ' . $e->getMessage(), 'error');
    }
    redirect_back('consultants.php');
}

// ── Load data ────────────────────────────────────────────────────────────────
$search = trim($_GET['q'] ?? '');
$tab    = ($_GET['tab'] ?? 'consultants') === 'applications' ? 'applications' : 'consultants';

// Consultant stats
$allCount    = (int)$conn->query("SELECT COUNT(*) FROM users WHERE role = 'consultant'")->fetchColumn();
$onlineCount = (int)$conn->query("SELECT COUNT(*) FROM users WHERE role = 'consultant' AND is_online = 1")->fetchColumn();
try {
    $pendingCount = (int)$conn->query("SELECT COUNT(*) FROM consultant_applications WHERE status = 'pending'")->fetchColumn();
} catch (Throwable $e) { $pendingCount = 0; }

// Consultant listing
[$limit, $offset, $page] = paginate(12);
$where  = "WHERE u.role = 'consultant'";
$params = [];
if ($search !== '') {
    $where .= " AND (u.name LIKE :s1 OR u.title LIKE :s2 OR u.phone LIKE :s3)";
    foreach (['s1','s2','s3'] as $k) $params[":$k"] = "%$search%";
}
$total = (int)$conn->prepare("SELECT COUNT(*) FROM users u $where")->execute($params) ? $conn->prepare("SELECT COUNT(*) FROM users u $where")->execute($params) : 0;
$cntStmt = $conn->prepare("SELECT COUNT(*) FROM users u $where"); $cntStmt->execute($params); $total = (int)$cntStmt->fetchColumn();

$cStmt = $conn->prepare("
    SELECT u.id, u.name, u.title, u.category, u.hourly_rate, u.phone, u.google_email,
           u.is_online, u.avatar, u.rating, u.reviews_count,
           COALESCE((SELECT SUM(cs.total_cost) FROM call_sessions cs WHERE cs.receiver_id = u.id AND cs.status = 'ended'),0) AS earned,
           COALESCE((SELECT COUNT(*) FROM call_sessions cs WHERE cs.receiver_id = u.id AND cs.status = 'ended' AND cs.duration_seconds > 0),0) AS calls
    FROM users u $where ORDER BY u.is_online DESC, u.name LIMIT $limit OFFSET $offset");
$cStmt->execute($params);
$consultants = $cStmt->fetchAll();

// Pending applications
$appStmt = $conn->prepare("SELECT * FROM consultant_applications WHERE status = 'pending' ORDER BY submitted_at ASC");
$appStmt->execute();
$applications = $appStmt->fetchAll();

$inputCls = 'w-full px-3 py-2.5 rounded-lg border border-slate-200 bg-white text-sm text-slate-800 focus:outline-none focus:ring-2 focus:ring-brand-500 placeholder-slate-400';

admin_header('Consultants', 'consultants',
    $allCount . ' consultants · ' . $onlineCount . ' online' . ($pendingCount > 0 ? " · $pendingCount pending" : ''),
    '<a href="?tab=applications" class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-amber-50 border border-amber-200 text-amber-700 text-xs font-semibold">'
    . icon('shield', 'w-4 h-4') . ' ' . $pendingCount . ' applications pending</a>');
?>

<!-- Tabs -->
<div class="px-6 pt-5 pb-0 flex items-center gap-1 border-b border-slate-200 bg-slate-50">
  <a href="?tab=consultants<?= $search !== '' ? '&q='.urlencode($search) : '' ?>"
     class="px-4 py-2 -mb-px text-sm font-medium rounded-t-lg border <?= $tab === 'consultants' ? 'border-slate-200 border-b-white bg-white text-brand-700' : 'border-transparent text-slate-500 hover:text-slate-800' ?>">
    <?= icon('consultant','w-4 h-4 inline -mt-0.5') ?> All Consultants <span class="ml-1 text-xs text-slate-400"><?= $allCount ?></span>
  </a>
  <a href="?tab=applications"
     class="px-4 py-2 -mb-px text-sm font-medium rounded-t-lg border <?= $tab === 'applications' ? 'border-slate-200 border-b-white bg-white text-brand-700' : 'border-transparent text-slate-500 hover:text-slate-800' ?> flex items-center gap-1.5">
    <?= icon('shield','w-4 h-4') ?> Pending Applications
    <?php if ($pendingCount > 0): ?>
      <span class="inline-flex items-center justify-center min-w-[1.25rem] h-5 px-1.5 rounded-full text-[11px] font-semibold bg-amber-400 text-slate-900"><?= $pendingCount ?></span>
    <?php endif; ?>
  </a>
  <a href="#add-consultant"
     class="ml-auto mb-1 inline-flex items-center gap-1.5 px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-semibold hover:bg-brand-700">
    <?= icon('users','w-4 h-4') ?> Add consultant
  </a>
</div>

<div class="p-6 space-y-6">

<?php if ($tab === 'consultants'): ?>

  <!-- Search -->
  <form method="get" class="flex gap-2 max-w-sm">
    <input type="hidden" name="tab" value="consultants">
    <input name="q" value="<?= e($search) ?>" placeholder="Search name, title, phone…"
           class="flex-1 h-9 px-3 rounded-lg border border-slate-200 bg-white text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <button class="h-9 px-4 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
    <?php if ($search): ?><a href="?tab=consultants" class="h-9 px-3 rounded-lg border text-sm text-slate-600 hover:bg-slate-50 inline-flex items-center">Clear</a><?php endif; ?>
  </form>

  <!-- Card grid -->
  <?php if (empty($consultants)): ?>
    <p class="text-slate-400 text-sm text-center py-16">No consultants found.</p>
  <?php else: ?>
  <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
    <?php foreach ($consultants as $c): ?>
    <div class="bg-white rounded-xl border border-slate-200 shadow-sm hover:shadow-md transition-shadow flex flex-col">
      <!-- Card header -->
      <div class="p-4 flex items-start gap-3">
        <div class="relative shrink-0">
          <?= avatar_html($c['name'], $c['avatar'] ? ($baseUrl . $subPath . '/' . ltrim($c['avatar'],'/')) : null, 52) ?>
          <span class="absolute bottom-0 right-0 w-3 h-3 rounded-full border-2 border-white <?= $c['is_online'] ? 'bg-emerald-500' : 'bg-slate-300' ?>"></span>
        </div>
        <div class="min-w-0 flex-1">
          <a href="user.php?id=<?= $c['id'] ?>" class="font-semibold text-slate-900 hover:text-brand-700 text-sm truncate block"><?= e($c['name']) ?></a>
          <p class="text-xs text-slate-500 truncate mt-0.5"><?= e($c['title'] ?? '—') ?></p>
          <?php if ($c['category']): ?>
            <span class="inline-block mt-1 px-2 py-0.5 rounded-md bg-teal-50 text-teal-700 text-[10px] font-medium"><?= e($c['category']) ?></span>
          <?php endif; ?>
        </div>
      </div>

      <!-- Stats strip -->
      <div class="grid grid-cols-3 divide-x divide-slate-100 border-t border-slate-100">
        <div class="px-3 py-2 text-center">
          <div class="text-xs text-slate-500">Rate</div>
          <div class="text-sm font-semibold text-slate-800">₹<?= number_format($c['hourly_rate'], 0) ?></div>
        </div>
        <div class="px-3 py-2 text-center">
          <div class="text-xs text-slate-500">Calls</div>
          <div class="text-sm font-semibold text-slate-800"><?= intval($c['calls']) ?></div>
        </div>
        <div class="px-3 py-2 text-center">
          <div class="text-xs text-slate-500">Earned</div>
          <div class="text-sm font-semibold text-slate-800"><?= money($c['earned']) ?></div>
        </div>
      </div>

      <!-- Rating + actions -->
      <div class="p-3 flex items-center justify-between gap-2 border-t border-slate-100">
        <div class="flex items-center gap-1 text-xs text-slate-500">
          <svg class="w-3.5 h-3.5 text-amber-400 fill-current" viewBox="0 0 24 24"><path d="M12 2l3.09 6.26L22 9.27l-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01L12 2z"/></svg>
          <span class="font-medium text-slate-700"><?= number_format((float)$c['rating'], 1) ?></span>
          <span>(<?= $c['reviews_count'] ?>)</span>
        </div>
        <!-- Edit modal trigger -->
        <button onclick="openEdit(<?= htmlspecialchars(json_encode(['id'=>$c['id'],'name'=>$c['name'],'phone'=>$c['phone']??'','google'=>$c['google_email']??'']),ENT_QUOTES) ?>)"
                class="inline-flex items-center gap-1 text-xs text-brand-600 hover:underline font-medium">
          <?= icon('key','w-3.5 h-3.5') ?> Sign-in
        </button>
      </div>
    </div>
    <?php endforeach; ?>
  </div>
  <?= pager_html($page, $limit, $total) ?>
  <?php endif; ?>

<?php else: /* applications tab */ ?>

  <?php if (empty($applications)): ?>
    <div class="bg-white border border-slate-200 rounded-xl px-6 py-16 text-center text-slate-400">
      <?= icon('check','w-10 h-10 mx-auto mb-3 text-emerald-400') ?>
      <p class="font-medium text-slate-700">No pending applications</p>
      <p class="text-sm mt-1">Consultant self-registration requests will appear here.</p>
    </div>
  <?php else: ?>
  <div class="space-y-4">
    <?php foreach ($applications as $a):
        $selfieSrc = $a['selfie_path'] ? ($baseUrl . $subPath . '/' . ltrim($a['selfie_path'],'/')) : null;
    ?>
    <div class="bg-white rounded-xl border border-slate-200 shadow-sm">
      <div class="p-5 flex flex-col sm:flex-row gap-5">
        <!-- Selfie -->
        <div class="shrink-0">
          <?php if ($selfieSrc): ?>
            <img src="<?= e($selfieSrc) ?>" class="w-24 h-24 rounded-xl object-cover border border-slate-200" alt="Selfie"
                 onerror="this.outerHTML='<div class=\'w-24 h-24 rounded-xl bg-slate-100 flex items-center justify-center text-slate-400 text-xs\'>No photo</div>'">
          <?php else: ?>
            <div class="w-24 h-24 rounded-xl bg-slate-100 flex items-center justify-center text-slate-400 text-2xl font-semibold"><?= e(mb_strtoupper(mb_substr($a['name'],0,1))) ?></div>
          <?php endif; ?>
        </div>

        <!-- Details -->
        <div class="flex-1 min-w-0 grid grid-cols-1 sm:grid-cols-2 gap-x-6 gap-y-1.5 text-sm">
          <div><span class="text-slate-500">Name</span> <span class="font-medium text-slate-900 ml-1"><?= e($a['name']) ?></span></div>
          <div><span class="text-slate-500">Phone</span> <span class="font-mono ml-1"><?= e($a['phone']) ?></span></div>
          <div><span class="text-slate-500">Email</span> <span class="ml-1 truncate"><?= e($a['email']) ?></span></div>
          <div><span class="text-slate-500">Aadhar</span> <span class="font-mono ml-1"><?= $a['aadhar_number'] ? '****&nbsp;****&nbsp;' . substr($a['aadhar_number'],-4) : '—' ?></span>
            <?php if ($a['aadhar_number']): ?><span class="text-xs text-slate-400 ml-1">(full: <?= e($a['aadhar_number']) ?>)</span><?php endif; ?>
          </div>
          <div><span class="text-slate-500">Title</span> <span class="ml-1"><?= e($a['title'] ?: '—') ?></span></div>
          <div><span class="text-slate-500">Category</span> <span class="ml-1"><?= e($a['category'] ?: '—') ?></span></div>
          <div><span class="text-slate-500">Rate</span> <span class="ml-1 font-medium">₹<?= number_format((float)$a['hourly_rate'], 0) ?>/hr</span></div>
          <div><span class="text-slate-500">Experience</span> <span class="ml-1"><?= intval($a['experience_years']) ?> yr<?= $a['experience_years'] != 1 ? 's' : '' ?></span></div>
          <?php if ($a['languages']): ?><div class="col-span-2"><span class="text-slate-500">Languages</span> <span class="ml-1"><?= e($a['languages']) ?></span></div><?php endif; ?>
          <?php if ($a['bio']): ?><div class="col-span-2 mt-1 text-slate-600 text-xs leading-relaxed bg-slate-50 rounded-lg p-2"><?= e($a['bio']) ?></div><?php endif; ?>
        </div>

        <!-- Actions -->
        <div class="flex flex-col gap-2 shrink-0 items-end justify-start">
          <span class="text-[11px] text-slate-400"><?= fmt_time($a['submitted_at']) ?></span>
          <form method="post">
            <?= csrf_field() ?>
            <input type="hidden" name="action" value="approve_application">
            <input type="hidden" name="app_id" value="<?= intval($a['id']) ?>">
            <input type="hidden" name="return_to" value="?tab=applications">
            <button class="w-full inline-flex items-center justify-center gap-1.5 px-4 py-2 rounded-lg bg-emerald-600 text-white text-sm font-semibold hover:bg-emerald-700">
              <?= icon('check','w-4 h-4') ?> Approve
            </button>
          </form>
          <form method="post" data-confirm="Reject this application?">
            <?= csrf_field() ?>
            <input type="hidden" name="action" value="reject_application">
            <input type="hidden" name="app_id" value="<?= intval($a['id']) ?>">
            <input type="hidden" name="return_to" value="?tab=applications">
            <input name="admin_note" placeholder="Rejection reason…" class="w-full px-3 py-1.5 rounded-lg border border-slate-200 text-xs text-slate-700 mb-1 focus:outline-none focus:ring-1 focus:ring-brand-500">
            <button class="w-full inline-flex items-center justify-center gap-1.5 px-4 py-2 rounded-lg border border-red-200 text-red-600 text-sm font-semibold hover:bg-red-50">
              <?= icon('close','w-4 h-4') ?> Reject
            </button>
          </form>
        </div>
      </div>
    </div>
    <?php endforeach; ?>
  </div>
  <?php endif; ?>
<?php endif; ?>

<!-- ══ Add consultant form ═════════════════════════════════════════════════ -->
<div id="add-consultant" class="scroll-mt-6">
<?php card_open('Add consultant directly', '', false); ?>
<form method="post" enctype="multipart/form-data" class="p-5 space-y-5">
  <?= csrf_field() ?>
  <input type="hidden" name="action" value="add">

  <p class="text-sm text-slate-500">Fill in the consultant's profile. After saving, they can sign in to the Expert app with the mobile number.</p>

  <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Full name *</label>
      <input name="name" required placeholder="e.g. Dr. Priya Sharma" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Mobile number *</label>
      <input name="phone" required placeholder="e.g. 9876543210" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Email address</label>
      <input name="email" type="email" placeholder="optional — auto-generated if blank" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Hourly rate (₹) *</label>
      <input name="hourly_rate" type="number" min="1" step="1" required placeholder="e.g. 500" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Title / designation</label>
      <input name="title" placeholder="e.g. Senior Tax Advisor" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Category</label>
      <select name="category" class="<?= $inputCls ?>">
        <option value="">— Select —</option>
        <?php foreach ($CATEGORIES as $cat): ?><option><?= $cat ?></option><?php endforeach; ?>
      </select>
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Experience (years)</label>
      <input name="experience_years" type="number" min="0" max="60" placeholder="e.g. 8" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Languages spoken</label>
      <input name="languages" placeholder="e.g. Hindi, English, Tamil" class="<?= $inputCls ?>">
    </div>
    <div class="space-y-1 sm:col-span-2">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Bio</label>
      <textarea name="bio" rows="3" placeholder="A short professional bio…" class="<?= $inputCls ?> resize-none"></textarea>
    </div>
    <div class="space-y-1">
      <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide">Profile photo</label>
      <input name="avatar" type="file" accept="image/*" class="w-full text-sm text-slate-600 file:mr-3 file:py-2 file:px-3 file:rounded-lg file:border file:border-slate-200 file:text-xs file:font-semibold file:text-slate-700 file:bg-slate-50 hover:file:bg-slate-100">
    </div>
  </div>

  <button class="inline-flex items-center gap-2 px-5 py-2.5 rounded-lg bg-brand-600 hover:bg-brand-700 text-white font-semibold text-sm">
    <?= icon('users','w-4 h-4') ?> Add consultant
  </button>
</form>
<?php card_close(); ?>
</div>

</div><!-- /p-6 -->

<!-- Sign-in link edit modal -->
<div id="edit-modal" class="hidden fixed inset-0 z-50 flex items-center justify-center bg-black/40 backdrop-blur-sm">
  <div class="bg-white rounded-2xl shadow-xl w-full max-w-md mx-4">
    <div class="flex items-center justify-between px-5 py-4 border-b border-slate-100">
      <h3 class="font-semibold text-slate-900">Update sign-in credentials</h3>
      <button onclick="closeEdit()" class="p-1.5 rounded-lg text-slate-400 hover:text-slate-700 hover:bg-slate-100"><?= icon('close','w-5 h-5') ?></button>
    </div>
    <div class="p-5 space-y-4">
      <p id="edit-modal-name" class="font-medium text-slate-800"></p>

      <form method="post" class="space-y-2">
        <?= csrf_field() ?>
        <input type="hidden" name="action" value="set_phone">
        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
        <input id="edit-id-phone" type="hidden" name="id">
        <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide block">Mobile number</label>
        <div class="flex gap-2">
          <input id="edit-phone" name="phone" placeholder="e.g. 9876543210"
                 class="flex-1 px-3 py-2.5 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
          <button class="px-4 py-2.5 rounded-lg bg-brand-600 text-white text-sm font-semibold hover:bg-brand-700">Save</button>
        </div>
      </form>

      <form method="post" class="space-y-2">
        <?= csrf_field() ?>
        <input type="hidden" name="action" value="set_google">
        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
        <input id="edit-id-google" type="hidden" name="id">
        <label class="text-xs font-semibold text-slate-600 uppercase tracking-wide block">Google / Gmail</label>
        <div class="flex gap-2">
          <input id="edit-google" name="google_email" type="email" placeholder="name@gmail.com"
                 class="flex-1 px-3 py-2.5 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
          <button class="px-4 py-2.5 rounded-lg bg-brand-600 text-white text-sm font-semibold hover:bg-brand-700">Save</button>
        </div>
      </form>
    </div>
  </div>
</div>

<script>
function openEdit(c) {
  document.getElementById('edit-modal-name').textContent = c.name;
  document.getElementById('edit-id-phone').value  = c.id;
  document.getElementById('edit-id-google').value = c.id;
  document.getElementById('edit-phone').value  = c.phone  || '';
  document.getElementById('edit-google').value = c.google || '';
  document.getElementById('edit-modal').classList.remove('hidden');
}
function closeEdit() { document.getElementById('edit-modal').classList.add('hidden'); }
document.getElementById('edit-modal').addEventListener('click', function(e) {
  if (e.target === this) closeEdit();
});
</script>

<?php admin_footer();
