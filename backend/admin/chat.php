<?php
/**
 * Admin: read-only view of one conversation, including photos, messages hidden by one side
 * ("deleted for me") and messages deleted for everyone (their content is not kept).
 */

require __DIR__ . '/_layout.php';
require_once __DIR__ . '/../helpers/chat_helper.php';

$db = new Database();
ChatHelper::ensureSchema($conn, $db->getDriver());

$id = intval($_GET['id'] ?? 0);
$stmt = $conn->prepare("
    SELECT cc.*, cl.name AS client_name, cl.avatar AS client_avatar, cl.email AS client_email, cl.phone AS client_phone,
           co.name AS consultant_name, co.avatar AS consultant_avatar, co.title AS consultant_title
    FROM chat_conversations cc JOIN users cl ON cl.id = cc.client_id JOIN users co ON co.id = cc.consultant_id
    WHERE cc.id = :id");
$stmt->execute([':id' => $id]);
$conv = $stmt->fetch();
if (!$conv) {
    flash('Conversation not found.', 'error');
    header('Location: chats.php');
    exit;
}

$stats = $conn->prepare("SELECT COUNT(*) AS total,
        SUM(CASE WHEN image_url IS NOT NULL THEN 1 ELSE 0 END) AS photos,
        SUM(CASE WHEN deleted_at IS NOT NULL THEN 1 ELSE 0 END) AS deleted
    FROM chat_messages WHERE conversation_id = :c");
$stats->execute([':c' => $id]);
$s = $stats->fetch();
$total = intval($s['total']);
$photos = intval($s['photos']);
$deleted = intval($s['deleted']);

// 100 messages per page, oldest first within a page. Without ?page= it opens on the latest messages.
[$limit, , ] = paginate(100);
$pages = max(1, (int)ceil($total / $limit));
$page = isset($_GET['page']) ? min(max(1, intval($_GET['page'])), $pages) : $pages;
$offset = ($page - 1) * $limit;
$msgs = $conn->prepare("SELECT * FROM chat_messages WHERE conversation_id = :c ORDER BY id ASC LIMIT $limit OFFSET $offset");
$msgs->execute([':c' => $id]);
$messages = $msgs->fetchAll();

$clientId = intval($conv['client_id']);

admin_header(
    $conv['client_name'] . ' ↔ ' . $conv['consultant_name'],
    'chats',
    number_format($total) . ' messages · started ' . fmt_time($conv['created_at']),
    '<a href="chats.php" class="px-3 py-2 rounded-lg border border-slate-200 text-sm text-slate-600 hover:bg-slate-50">All chats</a>'
);
?>

<div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
    <!-- Thread -->
    <div class="lg:col-span-2">
        <?php card_open('Conversation', badge('Read-only', 'slate'), false); ?>
        <div class="px-4 py-5 space-y-3 bg-slate-50 max-h-[70vh] overflow-y-auto" id="thread">
            <?php if (!$messages): ?>
                <p class="text-center text-sm text-slate-500 py-8">No messages in this conversation.</p>
            <?php endif; ?>
            <?php $lastDay = null; foreach ($messages as $m):
                $fromClient = intval($m['sender_id']) === $clientId;
                $day = fmt_time($m['created_at'], 'd M Y');
                if ($day !== $lastDay): $lastDay = $day; ?>
                    <div class="text-center"><span class="inline-block px-3 py-1 rounded-full bg-white border border-slate-200 text-xs text-slate-500"><?= e($day) ?></span></div>
                <?php endif; ?>
                <div class="flex <?= $fromClient ? 'justify-start' : 'justify-end' ?>">
                    <div class="max-w-[75%]">
                        <div class="text-[11px] text-slate-400 mb-1 <?= $fromClient ? '' : 'text-right' ?>">
                            <?= e($fromClient ? $conv['client_name'] : $conv['consultant_name']) ?> · <?= e(fmt_time($m['created_at'], 'h:i A')) ?>
                        </div>
                        <div class="rounded-2xl px-4 py-2.5 text-sm <?= !empty($m['deleted_at']) ? 'bg-white border border-dashed border-slate-300 text-slate-400 italic' : ($fromClient ? 'bg-white border border-slate-200 text-slate-800' : 'bg-brand-600 text-white') ?>">
                            <?php if (!empty($m['deleted_at'])): ?>
                                Deleted for everyone by the sender · <?= e(fmt_time($m['deleted_at'], 'd M, h:i A')) ?>
                            <?php else: ?>
                                <?php if (!empty($m['image_url'])): ?>
                                    <a href="<?= e($m['image_url']) ?>" target="_blank" rel="noopener noreferrer" class="block" title="Open full size">
                                        <img src="<?= e($m['image_url']) ?>" loading="lazy" alt="Photo"
                                             style="width:240px;max-width:100%;max-height:320px"
                                             class="block rounded-lg object-cover bg-slate-100 <?= $m['body'] !== '' ? 'mb-2' : '' ?>">
                                    </a>
                                <?php endif; ?>
                                <?php if ($m['body'] !== ''): ?><div class="whitespace-pre-wrap break-words"><?= e($m['body']) ?></div><?php endif; ?>
                            <?php endif; ?>
                        </div>
                        <?php $hidden = [];
                        if (!empty($m['hidden_client'])) $hidden[] = 'client';
                        if (!empty($m['hidden_consultant'])) $hidden[] = 'consultant';
                        if ($hidden): ?>
                            <div class="mt-1 text-[11px] text-amber-700 <?= $fromClient ? '' : 'text-right' ?>">Deleted for themselves by the <?= e(implode(' & ', $hidden)) ?></div>
                        <?php endif; ?>
                    </div>
                </div>
            <?php endforeach; ?>
        </div>
        <?= pager_html($page, $limit, $total, true) ?>
        <?php card_close(); ?>
    </div>

    <!-- Details -->
    <div class="space-y-6">
        <?php card_open('People'); ?>
            <a href="user.php?id=<?= $clientId ?>" class="flex items-center gap-3 p-2 -m-2 rounded-lg hover:bg-slate-50">
                <?= avatar_html($conv['client_name'], $conv['client_avatar'], 40) ?>
                <div class="min-w-0"><div class="font-medium text-slate-900"><?= e($conv['client_name']) ?></div>
                    <div class="text-xs text-slate-500"><?= e(contact_label(['email' => $conv['client_email'], 'phone' => $conv['client_phone']])) ?> · Client</div></div>
            </a>
            <div class="h-4"></div>
            <a href="user.php?id=<?= intval($conv['consultant_id']) ?>" class="flex items-center gap-3 p-2 -m-2 rounded-lg hover:bg-slate-50">
                <?= avatar_html($conv['consultant_name'], $conv['consultant_avatar'], 40) ?>
                <div class="min-w-0"><div class="font-medium text-slate-900"><?= e($conv['consultant_name']) ?></div>
                    <div class="text-xs text-slate-500"><?= e($conv['consultant_title'] ?: 'Consultant') ?></div></div>
            </a>
        <?php card_close(); ?>

        <?php card_open('Details'); ?>
            <dl class="text-sm space-y-3">
                <div class="flex justify-between"><dt class="text-slate-500">Messages</dt><dd class="font-medium"><?= number_format($total) ?></dd></div>
                <div class="flex justify-between"><dt class="text-slate-500">Photos</dt><dd class="font-medium"><?= $photos ?></dd></div>
                <div class="flex justify-between"><dt class="text-slate-500">Deleted for everyone</dt><dd class="font-medium"><?= $deleted ?></dd></div>
                <div class="flex justify-between"><dt class="text-slate-500">Unread (client / consultant)</dt><dd class="font-medium"><?= intval($conv['client_unread']) ?> / <?= intval($conv['consultant_unread']) ?></dd></div>
                <div class="flex justify-between"><dt class="text-slate-500">Last activity</dt><dd class="font-medium"><?= e(fmt_time($conv['last_message_at'])) ?></dd></div>
                <div class="flex justify-between items-center"><dt class="text-slate-500">Block status</dt><dd>
                    <?php if ($conv['client_blocked'] && $conv['consultant_blocked']): ?><?= badge('Both blocked', 'red') ?>
                    <?php elseif ($conv['client_blocked']): ?><?= badge('Client blocked consultant', 'red') ?>
                    <?php elseif ($conv['consultant_blocked']): ?><?= badge('Consultant blocked client', 'red') ?>
                    <?php else: ?><?= badge('Not blocked', 'green') ?><?php endif; ?>
                </dd></div>
            </dl>
        <?php card_close(); ?>

        <p class="text-xs text-slate-500 leading-relaxed px-1">
            Messages deleted for everyone are erased from the database, so their content can't be shown here.
            Messages someone deleted only for themselves are still shown, with a note.
        </p>
    </div>
</div>
<script>const t = document.getElementById('thread'); if (t) t.scrollTop = t.scrollHeight;</script>

<?php admin_footer();
