<?php
/**
 * Admin: threads posted by consultants (monitoring + moderation).
 * Open one with ?id= to read its comments.
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/posts_helper.php';

$db = new Database();
PostsHelper::ensureSchema($conn, $db->getDriver());

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_post_csrf();
    $action = $_POST['action'] ?? '';
    $id = intval($_POST['id'] ?? 0);
    try {
        if ($action === 'remove') {
            $conn->prepare("UPDATE posts SET deleted_at = :t, deleted_by = 'admin' WHERE id = :id AND deleted_at IS NULL")
                 ->execute([':t' => PostsHelper::nowUtc(), ':id' => $id]);
            flash('Thread removed. It no longer shows in the apps.');
        } elseif ($action === 'restore') {
            $conn->prepare("UPDATE posts SET deleted_at = NULL, deleted_by = NULL WHERE id = :id")->execute([':id' => $id]);
            flash('Thread restored.');
        } elseif ($action === 'delete_comment') {
            PostsHelper::deleteComment($conn, $id);
            flash('Comment deleted, along with any replies to it.');
        }
    } catch (PDOException $e) {
        flash('Database error: ' . $e->getMessage(), 'error');
    }
    redirect_back('threads.php');
}

function thread_status_badge($p) {
    if (empty($p['deleted_at'])) return badge('Live', 'green');
    return badge($p['deleted_by'] === 'admin' ? 'Removed by admin' : 'Deleted by author', 'red');
}

function thread_action_form($p) {
    $live = empty($p['deleted_at']);
    ob_start(); ?>
    <form method="post" class="inline" <?= $live ? 'data-confirm="Remove this thread from the apps?"' : '' ?>>
        <?= csrf_field() ?>
        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
        <input type="hidden" name="id" value="<?= intval($p['id']) ?>">
        <input type="hidden" name="action" value="<?= $live ? 'remove' : 'restore' ?>">
        <button class="text-sm font-medium <?= $live ? 'text-red-600 hover:text-red-700' : 'text-brand-600 hover:text-brand-700' ?>"><?= $live ? 'Remove' : 'Restore' ?></button>
    </form>
    <?php return ob_get_clean();
}

$postSelect = "SELECT p.*, u.name AS author_name, u.avatar AS author_avatar, u.title AS author_title,
        (SELECT COUNT(*) FROM post_likes l WHERE l.post_id = p.id) AS like_count,
        (SELECT COUNT(*) FROM post_comments c WHERE c.post_id = p.id) AS comment_count
    FROM posts p JOIN users u ON u.id = p.consultant_id";

// ---------------------------------------------------------------------------
// One thread with its comments
// ---------------------------------------------------------------------------
$viewId = intval($_GET['id'] ?? 0);
if ($viewId > 0) {
    $stmt = $conn->prepare("$postSelect WHERE p.id = :id");
    $stmt->execute([':id' => $viewId]);
    $post = $stmt->fetch();
    if (!$post) {
        flash('Thread not found.', 'error');
        header('Location: threads.php');
        exit;
    }
    // Newest comments first, each followed by its replies; 50 rows per page.
    [$limit, $offset, $page] = paginate(50);
    $countComments = $conn->prepare("SELECT COUNT(*) FROM post_comments WHERE post_id = :id");
    $countComments->execute([':id' => $viewId]);
    $total = (int)$countComments->fetchColumn();
    $cs = $conn->prepare("SELECT c.*, u.name AS user_name, u.avatar AS user_avatar, u.role AS user_role
                          FROM post_comments c JOIN users u ON u.id = c.user_id
                          WHERE c.post_id = :id ORDER BY COALESCE(c.parent_id, c.id) DESC, c.id ASC LIMIT $limit OFFSET $offset");
    $cs->execute([':id' => $viewId]);
    $comments = $cs->fetchAll();

    admin_header('Thread #' . $viewId, 'threads', 'Posted by ' . $post['author_name'],
        '<a href="threads.php" class="px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-700 hover:bg-slate-50">All threads</a>');
    ?>
    <div class="grid lg:grid-cols-5 gap-6">
        <div class="lg:col-span-2">
            <?php card_open('', '', true); ?>
            <div class="flex items-center gap-3 mb-4">
                <?= avatar_html($post['author_name'], $post['author_avatar'], 40) ?>
                <div class="min-w-0 flex-1">
                    <a href="user.php?id=<?= intval($post['consultant_id']) ?>" class="font-medium text-slate-900 hover:text-brand-600"><?= e($post['author_name']) ?></a>
                    <div class="text-xs text-slate-500"><?= e(fmt_time($post['created_at'])) ?></div>
                </div>
                <?= thread_status_badge($post) ?>
            </div>
            <?php if ($post['body'] !== ''): ?>
                <p class="text-sm text-slate-800 whitespace-pre-line break-words"><?= e($post['body']) ?></p>
            <?php endif; ?>
            <?php if ($post['image_url']): ?>
                <a href="<?= e($post['image_url']) ?>" target="_blank" rel="noopener"><img src="<?= e($post['image_url']) ?>" alt="Thread photo" loading="lazy" class="mt-3 rounded-lg border border-slate-200 max-h-96 w-full object-contain bg-slate-50"></a>
            <?php endif; ?>
            <div class="flex items-center justify-between mt-4 pt-4 border-t border-slate-100 text-sm text-slate-600">
                <span><?= intval($post['like_count']) ?> likes · <?= intval($post['comment_count']) ?> comments · <?= intval($post['share_count']) ?> shares</span>
                <?= thread_action_form($post) ?>
            </div>
            <?php card_close(); ?>
        </div>
        <div class="lg:col-span-3">
            <?php card_open('Comments (' . number_format($total) . ')', '', false); ?>
            <?php if (!$comments): ?>
                <p class="px-5 py-10 text-center text-sm text-slate-500">No comments on this thread.</p>
            <?php else: foreach ($comments as $c): ?>
                <?php $isReply = !empty($c['parent_id']); ?>
                <div class="flex items-start gap-3 py-3 pr-5 border-t border-slate-100 first:border-t-0 <?= $isReply ? 'pl-14 bg-slate-50/60' : 'pl-5' ?>">
                    <?= avatar_html($c['user_name'], $c['user_avatar'], $isReply ? 26 : 32) ?>
                    <div class="min-w-0 flex-1">
                        <div class="flex flex-wrap items-center gap-2 text-sm">
                            <a href="user.php?id=<?= intval($c['user_id']) ?>" class="font-medium text-slate-900 hover:text-brand-600"><?= e($c['user_name']) ?></a>
                            <?= role_badge($c['user_role']) ?>
                            <?= $isReply ? badge('Reply', 'slate') : '' ?>
                            <span class="text-xs text-slate-400"><?= e(fmt_time($c['created_at'])) ?></span>
                        </div>
                        <?php if ($c['body'] !== ''): ?>
                            <p class="text-sm text-slate-700 whitespace-pre-line break-words"><?= e($c['body']) ?></p>
                        <?php endif; ?>
                        <?php if (!empty($c['image_url'])): ?>
                            <a href="<?= e($c['image_url']) ?>" target="_blank" rel="noopener"><img src="<?= e($c['image_url']) ?>" alt="Attached GIF or photo" loading="lazy" class="mt-1 rounded-lg border border-slate-200 max-h-40 bg-slate-50"></a>
                        <?php endif; ?>
                    </div>
                    <form method="post" data-confirm="<?= $isReply ? 'Delete this reply?' : 'Delete this comment and its replies?' ?>">
                        <?= csrf_field() ?>
                        <input type="hidden" name="return_to" value="<?= e(current_page()) ?>">
                        <input type="hidden" name="id" value="<?= intval($c['id']) ?>">
                        <input type="hidden" name="action" value="delete_comment">
                        <button class="text-sm font-medium text-red-600 hover:text-red-700">Delete</button>
                    </form>
                </div>
            <?php endforeach; endif; ?>
            <?= pager_html($page, $limit, $total, true) ?>
            <?php card_close(); ?>
        </div>
    </div>
    <?php
    admin_footer();
    exit;
}

// ---------------------------------------------------------------------------
// List
// ---------------------------------------------------------------------------
$search = trim($_GET['q'] ?? '');
$filter = $_GET['filter'] ?? 'live';
[$limit, $offset, $page] = paginate(25);

$where = [];
$params = [];
if ($search !== '') {
    $where[] = "(u.name LIKE :s1 OR p.body LIKE :s2)";
    $params[':s1'] = "%$search%";
    $params[':s2'] = "%$search%";
}
if ($filter === 'live') $where[] = "p.deleted_at IS NULL";
if ($filter === 'removed') $where[] = "p.deleted_at IS NOT NULL";
if ($filter === 'photos') $where[] = "p.deleted_at IS NULL AND p.image_url IS NOT NULL";
$whereSql = $where ? 'WHERE ' . implode(' AND ', $where) : '';

$count = $conn->prepare("SELECT COUNT(*) FROM posts p JOIN users u ON u.id = p.consultant_id $whereSql");
$count->execute($params);
$total = (int)$count->fetchColumn();

$stmt = $conn->prepare("$postSelect $whereSql ORDER BY p.id DESC LIMIT $limit OFFSET $offset");
$stmt->execute($params);
$rows = $stmt->fetchAll();

$totals = [
    'live'     => (int)$conn->query("SELECT COUNT(*) FROM posts WHERE deleted_at IS NULL")->fetchColumn(),
    'likes'    => (int)$conn->query("SELECT COUNT(*) FROM post_likes")->fetchColumn(),
    'comments' => (int)$conn->query("SELECT COUNT(*) FROM post_comments")->fetchColumn(),
    'follows'  => (int)$conn->query("SELECT COUNT(*) FROM follows")->fetchColumn(),
];

admin_header('Threads', 'threads', 'Posts by consultants, shown to clients in the app');
?>

<div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
    <?= stat_card('Live threads', number_format($totals['live'])) ?>
    <?= stat_card('Likes', number_format($totals['likes'])) ?>
    <?= stat_card('Comments', number_format($totals['comments'])) ?>
    <?= stat_card('Follows', number_format($totals['follows'])) ?>
</div>

<?php card_open('', '', false); ?>
<form class="flex flex-wrap items-center gap-2 px-5 py-4 border-b border-slate-100">
    <input name="q" value="<?= e($search) ?>" placeholder="Search by consultant or text" class="flex-1 min-w-[200px] px-3 py-2 rounded-lg border border-slate-200 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500">
    <select name="filter" class="px-3 py-2 rounded-lg border border-slate-200 text-sm">
        <option value="live" <?= $filter === 'live' ? 'selected' : '' ?>>Live</option>
        <option value="photos" <?= $filter === 'photos' ? 'selected' : '' ?>>With photos</option>
        <option value="removed" <?= $filter === 'removed' ? 'selected' : '' ?>>Removed</option>
        <option value="all" <?= $filter === 'all' ? 'selected' : '' ?>>All</option>
    </select>
    <button class="px-4 py-2 rounded-lg bg-brand-600 text-white text-sm font-medium hover:bg-brand-700">Search</button>
</form>

<?php if (!$rows): ?>
    <p class="px-5 py-10 text-center text-sm text-slate-500">No threads found.</p>
<?php else: ?>
<div class="overflow-x-auto">
<table class="w-full text-sm">
    <thead class="text-xs uppercase text-slate-500 bg-slate-50">
        <tr>
            <th class="text-left font-medium px-5 py-3">Consultant</th>
            <th class="text-left font-medium px-5 py-3">Thread</th>
            <th class="text-left font-medium px-5 py-3">Engagement</th>
            <th class="text-left font-medium px-5 py-3">Posted</th>
            <th class="text-left font-medium px-5 py-3">Status</th>
            <th class="px-5 py-3"></th>
        </tr>
    </thead>
    <tbody>
    <?php foreach ($rows as $r): ?>
        <tr class="table-row border-t border-slate-100">
            <td class="px-5 py-3">
                <div class="flex items-center gap-3">
                    <?= avatar_html($r['author_name'], $r['author_avatar'], 32) ?>
                    <div class="min-w-0"><div class="font-medium text-slate-900 truncate"><?= e($r['author_name']) ?></div>
                        <div class="text-xs text-slate-500 truncate"><?= e($r['author_title'] ?: 'Consultant') ?></div></div>
                </div>
            </td>
            <td class="px-5 py-3 max-w-sm">
                <a href="threads.php?id=<?= intval($r['id']) ?>" class="flex items-center gap-3 group">
                    <?php if ($r['image_url']): ?>
                        <img src="<?= e($r['image_url']) ?>" alt="" loading="lazy" class="w-10 h-10 rounded-md object-cover bg-slate-100 shrink-0">
                    <?php endif; ?>
                    <span class="truncate text-slate-700 group-hover:text-brand-600"><?= e($r['body'] !== '' ? $r['body'] : 'Photo') ?></span>
                </a>
            </td>
            <td class="px-5 py-3 text-slate-700 whitespace-nowrap"><?= intval($r['like_count']) ?> likes · <?= intval($r['comment_count']) ?> comments · <?= intval($r['share_count']) ?> shares</td>
            <td class="px-5 py-3 text-slate-500 whitespace-nowrap"><?= e(time_ago($r['created_at'])) ?></td>
            <td class="px-5 py-3"><?= thread_status_badge($r) ?></td>
            <td class="px-5 py-3 text-right whitespace-nowrap">
                <a href="threads.php?id=<?= intval($r['id']) ?>" class="text-brand-600 font-medium mr-3">Open</a>
                <?= thread_action_form($r) ?>
            </td>
        </tr>
    <?php endforeach; ?>
    </tbody>
</table>
</div>
<?php endif; ?>
<?= pager_html($page, $limit, $total, true) ?>
<?php card_close(); ?>

<?php admin_footer();
