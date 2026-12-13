import { readFile } from 'node:fs/promises';
import { before, after, beforeEach, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, documentId, getCountFromServer, getDoc, getDocs, limit, onSnapshot, orderBy, query, runTransaction, serverTimestamp, setDoc, startAfter, updateDoc, where, writeBatch } from 'firebase/firestore';
import assert from 'node:assert/strict';

// Project demo dan host emulator wajib: tes ini tidak boleh menyentuh cloud.
assert.ok(process.env.FIRESTORE_EMULATOR_HOST, 'Jalankan melalui firebase emulators:exec');
let env;
const recipe = (authorId = 'owner') => ({
  title: 'Sup Ayam', authorId, authorName: authorId, authorAvatar: '',
  image: 'https://example.com/sup.jpg', ingredients: [{ name: 'Ayam', amount: '500 g' }],
  steps: [{ title: 'Rebus', description: 'Rebus hingga matang.' }],
  likesCount: 0, recooksCount: 0, verified: false,
  createdAt: serverTimestamp(),
});
const report = {
  recipeId: 'recipe1', recipeTitle: 'Sup Ayam', reporterId: 'owner',
  reporterName: 'owner', reason: 'Spam', status: 'open', createdAt: serverTimestamp(),
};
const signedIn = (uid) => env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' } }).firestore();
const signedInEmail = (uid, email) => env.authenticatedContext(uid, { firebase: { sign_in_provider: 'password' }, email }).firestore();
const guest = () => env.unauthenticatedContext().firestore();
const at = (db, path) => doc(db, path);

before(async () => {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  env = await initializeTestEnvironment({
    projectId: 'demo-resep-oma',
    firestore: { host, port: Number(port), rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(async () => { await env?.cleanup(); });
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const [uid, role, status] of [
      ['admin', 'admin', 'active'], ['owner', 'user', 'active'],
      ['other', 'user', 'active'], ['suspended', 'user', 'suspended'],
      ['banned', 'user', 'banned'], ['legacy', 'user', undefined],
      ['nullStatus', 'user', null], ['unknownStatus', 'user', 'unknown'],
      ['suspendedAdmin', 'admin', 'suspended'],
    ]) {
      await setDoc(at(db, `users/${uid}`), { name: uid, role, ...(status !== undefined ? { status } : {}) });
    }
    await setDoc(at(db, 'recipes/recipe1'), { ...recipe(), likesCount: 3 });
    await setDoc(at(db, 'favorites/owner__recipe1'), { uid: 'owner', recipeId: 'recipe1' });
    await setDoc(at(db, 'reports/report1'), { reporterId: 'owner', recipeId: 'recipe1', reason: 'Foto salah', status: 'open' });
  });
});

test('Admin menghapus resep orang lain: berhasil', async () => {
  await assertSucceeds(deleteDoc(at(signedIn('admin'), 'recipes/recipe1')));
});
test('User biasa menghapus resep orang lain: ditolak', async () => {
  await assertFails(deleteDoc(at(signedIn('other'), 'recipes/recipe1')));
});
test('Pemilik aktif mengubah dan menghapus resep sendiri: berhasil', async () => {
  const ref = at(signedIn('owner'), 'recipes/recipe1');
  await assertSucceeds(updateDoc(ref, { title: 'Sup Baru' }));
  await assertSucceeds(deleteDoc(ref));
});
test('User suspended/banned/status tidak valid membuat resep: ditolak', async () => {
  for (const uid of ['suspended', 'banned', 'nullStatus', 'unknownStatus']) {
    await assertFails(setDoc(at(signedIn(uid), `recipes/${uid}`), recipe(uid)));
  }
});
test('Suspended tidak bisa mengedit/menghapus resep sendiri; admin suspended juga ditolak', async () => {
  await env.withSecurityRulesDisabled((context) => setDoc(at(context.firestore(), 'recipes/blocked'), recipe('suspended')));
  await assertFails(updateDoc(at(signedIn('suspended'), 'recipes/blocked'), { title: 'Ubah' }));
  await assertFails(deleteDoc(at(signedIn('suspended'), 'recipes/blocked')));
  await assertFails(deleteDoc(at(signedIn('suspendedAdmin'), 'recipes/recipe1')));
});
test('User mengubah role/status sendiri: ditolak', async () => {
  await assertFails(updateDoc(at(signedIn('owner'), 'users/owner'), { role: 'admin' }));
  await assertFails(updateDoc(at(signedIn('banned'), 'users/banned'), { status: 'active' }));
});
test('Registrasi profil akun baru: berhasil', async () => {
  await assertSucceeds(setDoc(at(signedIn('newUser'), 'users/newUser'), {
    name: 'newUser', email: 'baru@example.com', role: 'user', status: 'active', pending: false,
  }));
  await assertSucceeds(setDoc(at(signedIn('newUser'), 'recipes/new'), recipe('newUser')));
});
test('Registrasi dengan role admin atau UID orang lain: ditolak', async () => {
  await assertFails(setDoc(at(signedIn('newUser'), 'users/newUser'), { role: 'admin', status: 'active' }));
  await assertFails(setDoc(at(signedIn('newUser'), 'users/someoneElse'), { role: 'user', status: 'active' }));
});
test('Tamu unauthenticated membaca resep/detail/katalog: berhasil', async () => {
  await assertSucceeds(getDoc(at(guest(), 'recipes/recipe1')));
  await assertSucceeds(getDocs(collection(guest(), 'recipes')));
});
test('Tamu membaca users, favorites, reports: ditolak', async () => {
  for (const path of ['users/owner', 'favorites/owner__recipe1', 'reports/report1']) {
    await assertFails(getDoc(at(guest(), path)));
  }
});
test('Tamu membuat resep/favorit/laporan/profil: ditolak', async () => {
  await assertFails(setDoc(at(guest(), 'recipes/new'), recipe()));
  await assertFails(setDoc(at(guest(), 'favorites/owner__new'), { uid: 'owner', recipeId: 'new' }));
  await assertFails(setDoc(at(guest(), 'reports/new'), { reporterId: 'owner', reason: 'Spam', status: 'open' }));
  await assertFails(setDoc(at(guest(), 'users/owner'), { role: 'user', status: 'active' }));
});
test('Sesi Firebase anonymous hanya dapat membaca resep', async () => {
  const db = env.authenticatedContext('anonymous', { firebase: { sign_in_provider: 'anonymous' } }).firestore();
  await assertSucceeds(getDoc(at(db, 'recipes/recipe1')));
  await assertFails(getDoc(at(db, 'users/owner')));
  await assertFails(setDoc(at(db, 'users/anonymous'), { role: 'user', status: 'active' }));
  await assertFails(setDoc(at(db, 'recipes/new'), recipe('anonymous')));
  await assertFails(setDoc(at(db, 'favorites/anonymous__new'), { uid: 'anonymous', recipeId: 'new' }));
});
test('Akun login tanpa dokumen user membuat resep: ditolak', async () => {
  await assertFails(setDoc(at(signedIn('noProfile'), 'recipes/new'), recipe('noProfile')));
});
test('User aktif tidak bisa memalsukan authorId', async () => {
  await assertFails(setDoc(at(signedIn('owner'), 'recipes/new'), recipe('other')));
  await assertFails(updateDoc(at(signedIn('owner'), 'recipes/recipe1'), { authorId: 'other' }));
});
test('Akun lama tanpa status dianggap aktif tetapi tidak boleh mengubah role/status sendiri', async () => {
  await assertSucceeds(setDoc(at(signedIn('legacy'), 'recipes/new'), recipe('legacy')));
  await assertSucceeds(updateDoc(at(signedIn('legacy'), 'users/legacy'), { name: 'Nama Baru' }));
  await assertFails(updateDoc(at(signedIn('legacy'), 'users/legacy'), { status: 'active' }));
  await assertFails(updateDoc(at(signedIn('legacy'), 'users/legacy'), { role: 'admin' }));
  await assertSucceeds(updateDoc(at(signedIn('admin'), 'users/legacy'), { status: 'active' }));
});
test('Admin mengubah/menghapus resep orang lain, user tidak bisa menambah field email', async () => {
  await assertSucceeds(updateDoc(at(signedIn('admin'), 'recipes/recipe1'), { title: 'Dimoderasi' }));
  await assertFails(updateDoc(at(signedIn('owner'), 'recipes/recipe1'), { email: 'privat@example.com' }));
  await assertFails(setDoc(at(signedIn('owner'), 'recipes/private'), { ...recipe(), authorEmail: 'privat@example.com' }));
});
test('User tidak membaca profil orang lain; admin membaca daftar, tanpa delete profil', async () => {
  await assertSucceeds(getDoc(at(signedIn('owner'), 'users/owner')));
  await assertFails(getDoc(at(signedIn('other'), 'users/owner')));
  await assertSucceeds(getDocs(collection(signedIn('admin'), 'users')));
  await assertFails(deleteDoc(at(signedIn('admin'), 'users/owner')));
});
test('Catatan pending hanya bisa dibaca dan dihapus oleh pemilik emailnya', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'users/pending1'), {
      name: 'Undangan', email: 'baru@example.com', role: 'user', status: 'baru',
      pending: true, createdAt: serverTimestamp(),
    });
  });
  const pendingQ = (db) => query(collection(db, 'users'),
    where('email', '==', 'baru@example.com'), where('pending', '==', true));
  const owner = signedInEmail('newUser', 'baru@example.com');
  const found = await assertSucceeds(getDocs(pendingQ(owner)));
  assert.equal(found.size, 1);
  const other = signedInEmail('other', 'lain@example.com');
  await assertFails(getDocs(pendingQ(other)));
  await assertFails(deleteDoc(at(other, 'users/pending1')));
  await assertFails(deleteDoc(at(owner, 'users/owner')));
  await assertSucceeds(deleteDoc(at(owner, 'users/pending1')));
});
test('Admin memblokir pengguna tanpa menghapus dokumen; akun tidak dapat membuka blokir sendiri', async () => {
  await assertSucceeds(updateDoc(at(signedIn('admin'), 'users/owner'), { status: 'banned' }));
  assert.equal((await getDoc(at(signedIn('admin'), 'users/owner'))).data().status, 'banned');
  await assertFails(updateDoc(at(signedIn('owner'), 'users/owner'), { status: 'active' }));
  await assertFails(setDoc(at(signedIn('owner'), 'recipes/new'), recipe()));
  await assertFails(updateDoc(at(signedIn('admin'), 'users/admin'), { status: 'banned' }));
});
test('Listener profil menerima perubahan suspended dan banned', async () => {
  const ref = at(signedIn('owner'), 'users/owner');
  const received = [];
  let stop;
  const changes = new Promise((resolve, reject) => {
    stop = onSnapshot(ref, (snapshot) => {
      const status = snapshot.data().status;
      received.push(status);
      if (status === 'active') updateDoc(at(signedIn('admin'), 'users/owner'), { status: 'suspended' }).catch(reject);
      if (status === 'suspended') updateDoc(at(signedIn('admin'), 'users/owner'), { status: 'banned' }).catch(reject);
      if (status === 'banned') resolve();
    }, reject);
  });
  try {
    await Promise.race([changes, new Promise((_, reject) => setTimeout(() => reject(new Error('Listener timeout')), 10000).unref())]);
    assert.ok(received.includes('suspended') && received.includes('banned'));
  } finally { stop?.(); }
});
test('Favorit hanya milik sendiri: get baru, query, create/update/delete', async () => {
  const db = signedIn('owner');
  const ref = at(db, 'favorites/owner__new');
  await assertSucceeds(getDoc(ref));
  await assertSucceeds(setDoc(ref, { uid: 'owner', recipeId: 'new' }));
  await assertSucceeds(updateDoc(ref, { createdAt: new Date() }));
  await assertSucceeds(getDocs(query(collection(db, 'favorites'), where('uid', '==', 'owner'))));
  await assertFails(getDoc(at(signedIn('other'), 'favorites/owner__new')));
  await assertFails(getDoc(at(signedIn('admin'), 'favorites/owner__new')));
  await assertFails(updateDoc(ref, { uid: 'other' }));
  await assertFails(deleteDoc(at(signedIn('other'), 'favorites/owner__new')));
  await assertSucceeds(deleteDoc(ref));
});
test('Query batch favorit dan suka menerima ID yang belum disimpan, hanya untuk pemilik', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    await setDoc(at(context.firestore(), 'likes/owner__recipe1'), { uid: 'owner', recipeId: 'recipe1' });
  });
  for (const name of ['favorites', 'likes']) {
    const read = (uid) => getDocs(query(collection(signedIn(uid), name),
      where('uid', '==', 'owner'), where('recipeId', 'in', ['recipe1', 'belum-disimpan'])));
    const result = await assertSucceeds(read('owner'));
    assert.deepEqual(result.docs.map((item) => item.id), ['owner__recipe1']);
    await assertFails(read('other'));
  }
});
test('Laporan: user membuat, hanya admin membaca/mengubah/menghapus', async () => {
  const path = 'reports/owner__recipe1';
  await assertSucceeds(setDoc(at(signedIn('owner'), path), report));
  await assertFails(getDoc(at(signedIn('owner'), path)));
  await assertFails(updateDoc(at(signedIn('owner'), path), { status: 'resolved' }));
  await assertSucceeds(getDocs(collection(signedIn('admin'), 'reports')));
  await assertSucceeds(updateDoc(at(signedIn('admin'), path), { status: 'resolved', resolvedAt: serverTimestamp() }));
  await assertSucceeds(deleteDoc(at(signedIn('admin'), path)));
});
test('Laporan harus valid dan hanya boleh dibuat sekali per akun dan resep', async () => {
  const db = signedIn('owner');
  const ref = at(db, 'reports/owner__recipe1');
  for (const invalid of [
    { recipeTitle: 123 }, { recipeTitle: 'Judul lain' },
    { reason: 'a'.repeat(501) }, { createdAt: new Date() },
  ]) {
    await assertFails(setDoc(ref, { ...report, ...invalid }));
  }
  await assertFails(setDoc(at(db, 'reports/other-id'), report));
  await assertFails(setDoc(at(db, 'reports/owner__missing'), { ...report, recipeId: 'missing' }));
  await assertSucceeds(setDoc(ref, report));
  await assertFails(setDoc(ref, report));
});

test('Profil menolak tipe salah saat dibuat dan diperbarui', async () => {
  const profile = { name: 'Oma', email: 'oma@example.com', role: 'user', status: 'active' };
  const newRef = at(signedIn('newUser'), 'users/newUser');
  const owner = at(signedIn('owner'), 'users/owner');
  for (const invalid of [{ name: 123 }, { email: [] }, { avatar: true }]) {
    await assertFails(setDoc(newRef, { ...profile, ...invalid }));
    await assertFails(updateDoc(owner, invalid));
  }
  await assertSucceeds(setDoc(newRef, { ...profile, avatar: null }));
  await assertSucceeds(updateDoc(owner, { name: 'Oma Baru', avatar: null }));
  await env.withSecurityRulesDisabled((context) =>
    updateDoc(at(context.firestore(), 'users/owner'), { avatar: 123 }));
  await assertSucceeds(updateDoc(owner, { email: 'oma@example.com' }));
});

test('Resep menolak tipe yang salah, termasuk elemen terakhir daftar', async () => {
  const db = signedIn('owner');
  const ref = at(db, 'recipes/validated');
  const valid = {
    ...recipe(), code: '#RSP-1234', description: 'Resep keluarga',
    category: 'Nusantara', filterKey: 'nusantara', cookTime: '30 menit', servings: '4 porsi',
    difficulty: 'Mudah', status: 'published', authorAvatar: 'https://example.com/oma.png',
    images: ['https://example.com/sup2.png', 'https://example.com/sup3.png'],
    updatedAt: serverTimestamp(),
  };
  const ingredients = Array(12).fill(valid.ingredients[0]);
  const steps = Array(12).fill(valid.steps[0]);
  for (const invalid of [
    { category: 1 }, { description: false }, { images: [123] }, { cookTime: [] },
    { image: 'file:///foto.jpg' },
    { ingredients: ['bukan bahan'] }, { ingredients: [...ingredients, ingredients[0]] },
    { ingredients: [...ingredients.slice(0, -1), { name: 'Ayam', amount: 2 }] },
    { steps: [...steps.slice(0, -1), { title: 'Rebus', description: 123 }] },
  ]) {
    await assertFails(setDoc(ref, { ...valid, ...invalid }));
    await assertFails(updateDoc(at(db, 'recipes/recipe1'), invalid));
  }
  await assertSucceeds(setDoc(ref, { ...valid, ingredients, steps }));
  await assertSucceeds(updateDoc(ref, {
    title: 'Diubah',
    images: ['https://example.com/baru2.png', 'https://example.com/baru3.png'],
    updatedAt: serverTimestamp(),
    ingredients: ingredients.map((row) => ({ ...row, name: 'Ikan' })),
    steps: steps.map((row) => ({ ...row, title: 'Goreng' })),
  }));
});

test('Tanggal terbit berasal dari server dan tidak dapat diubah', async () => {
  const owner = at(signedIn('owner'), 'recipes/tanggal');
  const future = new Date('2099-01-01T00:00:00Z');
  await assertFails(setDoc(owner, { ...recipe(), createdAt: future }));
  const undated = recipe();
  delete undated.createdAt;
  await assertFails(setDoc(owner, undated));
  await assertSucceeds(setDoc(owner, recipe()));
  await assertFails(updateDoc(owner, { createdAt: future }));
  await assertFails(updateDoc(at(signedIn('admin'), 'recipes/tanggal'), { createdAt: future }));
});

test('Kursor katalog melewati resep dengan waktu terbit sama tanpa duplikasi', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    const batch = writeBatch(context.firestore());
    for (const id of ['a', 'b', 'c']) {
      batch.set(at(context.firestore(), `recipes/${id}`), { ...recipe(), createdAt: new Date(2000) });
    }
    await batch.commit();
  });
  const catalog = query(collection(guest(), 'recipes'), orderBy('createdAt', 'desc'));
  const first = await getDocs(query(catalog, limit(2)));
  const next = await getDocs(query(catalog, startAfter(first.docs.at(-1)), limit(2)));
  assert.deepEqual([...first.docs, ...next.docs].map((d) => d.id), ['recipe1', 'c', 'b', 'a']);
});

test('Admin dapat membuka halaman data lama tanpa tanggal dan menghitung total', async () => {
  await env.withSecurityRulesDisabled((context) =>
    setDoc(at(context.firestore(), 'reports/report2'), { status: 'resolved' }));
  const db = signedIn('admin');
  const users = query(collection(db, 'users'), orderBy(documentId()));
  const firstUser = (await getDocs(query(users, limit(1)))).docs[0];
  const secondUser = (await getDocs(query(users, startAfter(firstUser), limit(1)))).docs[0];
  assert.deepEqual([firstUser.id, secondUser.id], ['admin', 'banned']);
  assert.equal(firstUser.data().createdAt, undefined);
  assert.equal((await getCountFromServer(users)).data().count, 9);
  const reports = query(collection(db, 'reports'), orderBy(documentId()));
  const firstReport = (await getDocs(query(reports, limit(1)))).docs[0];
  const secondReport = (await getDocs(query(reports, startAfter(firstReport), limit(1)))).docs[0];
  assert.deepEqual([firstReport.id, secondReport.id], ['report1', 'report2']);
  assert.equal((await getCountFromServer(query(collection(db, 'reports'),
    where('status', '==', 'open')))).data().count, 1);
});

test('Dua transaksi favorit untuk resep sama tidak kehilangan perubahan', async () => {
  const toggle = (db) => runTransaction(db, async (tx) => {
    const ref = at(db, 'favorites/other__recipe1');
    const liked = !(await tx.get(ref)).exists();
    if (liked) tx.set(ref, { uid: 'other', recipeId: 'recipe1', createdAt: serverTimestamp() });
    else tx.delete(ref);
    return liked;
  });
  const results = await Promise.all([toggle(signedIn('other')), toggle(signedIn('other'))]);
  assert.deepEqual(results.sort(), [false, true]);
  assert.equal((await getDoc(at(signedIn('other'), 'favorites/other__recipe1'))).exists(), false);
});
test('Koleksi dan subkoleksi lain ditolak tanpa wildcard permisif', async () => {
  for (const db of [guest(), signedIn('owner'), signedIn('admin')]) {
    await assertFails(setDoc(at(db, 'unknown/doc'), { value: 1 }));
    await assertFails(getDoc(at(db, 'unknown/doc')));
    await assertFails(getDoc(at(db, 'recipes/recipe1/private/doc')));
  }
});

test('Suka memerlukan transaksi penghitung; tamu dan akun lain tidak dapat memalsukan', async () => {
  const db = signedIn('other');
  await assertFails(updateDoc(at(db, 'recipes/recipe1'), { likesCount: 4 }));
  await assertFails(setDoc(at(db, 'likes/other__recipe1'), {
    uid: 'other', recipeId: 'recipe1', createdAt: serverTimestamp(),
  }));
  const batch = writeBatch(db);
  batch.update(at(db, 'recipes/recipe1'), { likesCount: 4 });
  batch.set(at(db, 'likes/other__recipe1'), {
    uid: 'other', recipeId: 'recipe1', createdAt: serverTimestamp(),
  });
  batch.set(at(db, 'notifications/like-other__recipe1'), {
    recipientId: 'owner', actorId: 'other', recipeId: 'recipe1',
    kind: 'like', title: 'Sup Ayam', seen: false, createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
  assert.equal((await getDoc(at(db, 'recipes/recipe1'))).data().likesCount, 4);
  await assertFails(getDoc(at(signedIn('owner'), 'likes/other__recipe1')));
  await assertSucceeds(getDoc(at(signedIn('owner'), 'notifications/like-other__recipe1')));
  await assertFails(getDoc(at(signedIn('admin'), 'notifications/like-other__recipe1')));
  await assertFails(updateDoc(at(db, 'notifications/like-other__recipe1'), { seen: true }));
  await assertSucceeds(updateDoc(at(signedIn('owner'), 'notifications/like-other__recipe1'), { seen: true }));
  // Notifikasi like tidak boleh dihapus selama like masih ada.
  await assertFails(deleteDoc(at(db, 'notifications/like-other__recipe1')));
  const undo = writeBatch(db);
  undo.update(at(db, 'recipes/recipe1'), { likesCount: 3 });
  undo.delete(at(db, 'likes/other__recipe1'));
  undo.delete(at(db, 'notifications/like-other__recipe1'));
  await assertSucceeds(undo.commit());
  assert.equal((await getDoc(at(signedIn('owner'), 'notifications/like-other__recipe1'))).exists(), false);
});

test('Recook hanya sekali per akun dan angka tidak bisa dinaikkan sendiri', async () => {
  const db = signedIn('other');
  await assertFails(updateDoc(at(db, 'recipes/recipe1'), { recooksCount: 1 }));
  const batch = writeBatch(db);
  batch.update(at(db, 'recipes/recipe1'), { recooksCount: 1 });
  batch.set(at(db, 'recooks/other__recipe1'), {
    uid: 'other', recipeId: 'recipe1', createdAt: serverTimestamp(),
  });
  batch.set(at(db, 'notifications/recook-other__recipe1'), {
    recipientId: 'owner', actorId: 'other', recipeId: 'recipe1',
    kind: 'recook', title: 'Sup Ayam', seen: false, createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
  await assertFails(setDoc(at(db, 'recooks/other__recipe1'), {
    uid: 'other', recipeId: 'recipe1', createdAt: serverTimestamp(),
  }));
  await assertFails(deleteDoc(at(db, 'recooks/other__recipe1')));
});

test('Ulasan membuat notifikasi nyata untuk pemilik resep saja', async () => {
  const db = signedIn('other');
  const batch = writeBatch(db);
  batch.set(at(db, 'recipes/recipe1/comments/other__recipe1'), {
    authorId: 'other', authorName: 'other', text: 'Enak', rating: 4,
    createdAt: serverTimestamp(),
  });
  batch.set(at(db, 'notifications/comment-other__recipe1'), {
    recipientId: 'owner', actorId: 'other', recipeId: 'recipe1',
    eventId: 'other__recipe1', kind: 'comment', title: 'Sup Ayam',
    seen: false, createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDocs(query(collection(signedIn('owner'), 'notifications'),
    where('recipientId', '==', 'owner'))));
  await assertFails(getDocs(query(collection(signedIn('admin'), 'notifications'),
    where('recipientId', '==', 'owner'))));
  await assertFails(setDoc(at(db, 'notifications/comment-fake'), {
    recipientId: 'owner', actorId: 'other', recipeId: 'recipe1',
    eventId: 'fake', kind: 'comment', title: 'Sup Ayam',
    seen: false, createdAt: serverTimestamp(),
  }));
});

test('Ulasan & rating publik, identitas penulis dan nilai tidak bisa dipalsukan', async () => {
  const path = 'recipes/recipe1/comments/other__recipe1';
  await assertSucceeds(setDoc(at(signedIn('other'), path), {
    authorId: 'other', authorName: 'other', text: 'Enak', rating: 5,
    createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDocs(collection(guest(), 'recipes/recipe1/comments')));
  await assertSucceeds(updateDoc(at(signedIn('other'), path), { text: 'Lebih enak', rating: 4 }));
  await assertFails(setDoc(at(signedIn('other'), 'recipes/recipe1/comments/spam'), {
    authorId: 'other', authorName: 'other', text: 'Spam', rating: 5,
    createdAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(at(signedIn('owner'), path), { rating: 1 }));
  await assertFails(updateDoc(at(signedIn('other'), path), { authorId: 'owner' }));
  await assertFails(setDoc(at(signedIn('owner'), 'recipes/recipe1/comments/owner__recipe1'), {
    authorId: 'other', authorName: 'Palsu', text: 'Spam', rating: 9,
    createdAt: serverTimestamp(),
  }));
  await assertFails(deleteDoc(at(guest(), path)));
  await assertSucceeds(deleteDoc(at(signedIn('other'), path)));
});

test('Ikuti hanya akun aktif; hitungan pengikut dapat dibaca pemilik akun', async () => {
  const db = signedIn('other');
  const path = 'follows/other__owner';
  await assertSucceeds(setDoc(at(db, path), {
    followerId: 'other', followingId: 'owner', createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDocs(query(collection(signedIn('owner'), 'follows'),
    where('followingId', '==', 'owner'))));
  await assertFails(getDoc(at(signedIn('admin'), path)));
  await assertFails(setDoc(at(signedIn('banned'), 'follows/banned__owner'), {
    followerId: 'banned', followingId: 'owner', createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(at(db, 'follows/other__other'), {
    followerId: 'other', followingId: 'other', createdAt: serverTimestamp(),
  }));
  await assertSucceeds(deleteDoc(at(db, path)));
});

test('Draf hanya dapat dibaca dan diedit pemilik aktif', async () => {
  const data = {
    uid: 'owner', title: 'Sup belum selesai', description: '', category: '',
    cookTime: '', servings: '', difficulty: '', ingredients: [], steps: [],
    updatedAt: serverTimestamp(),
  };
  await assertSucceeds(setDoc(at(signedIn('owner'), 'drafts/owner'), data));
  await assertSucceeds(getDoc(at(signedIn('owner'), 'drafts/owner')));
  await assertFails(getDoc(at(signedIn('other'), 'drafts/owner')));
  await assertFails(getDoc(at(guest(), 'drafts/owner')));
  await assertFails(setDoc(at(signedIn('suspended'), 'drafts/suspended'), { ...data, uid: 'suspended' }));
  await assertFails(setDoc(at(signedIn('owner'), 'drafts/owner'), { ...data, image: 'file:///private/photo' }));
  await assertFails(setDoc(at(signedIn('owner'), 'drafts/owner'), { ...data, revision: 1 }));
  await assertSucceeds(setDoc(at(signedIn('owner'), 'drafts/owner'), { ...data, revision: 'revisi-1' }));
  await assertSucceeds(setDoc(at(signedIn('owner'), 'drafts/owner'), data));
  await assertSucceeds(deleteDoc(at(signedIn('owner'), 'drafts/owner')));
});

test('Nama penulis resep/ulasan tidak bisa dipalsukan; profil baru dapat disinkronkan', async () => {
  const db = signedIn('owner');
  await assertFails(setDoc(at(db, 'recipes/fakeAuthor'), {
    ...recipe('owner'), authorName: 'Admin Palsu',
  }));
  await assertFails(setDoc(at(db, 'recipes/recipe1/comments/owner__recipe1'), {
    authorId: 'owner', authorName: 'Admin Palsu', text: 'Hebat', rating: 5,
    createdAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(at(db, 'recipes/recipe1'), { authorName: 'Admin Palsu' }));
  await assertSucceeds(updateDoc(at(db, 'users/owner'), { name: 'Oma Baru' }));
  await assertSucceeds(updateDoc(at(db, 'recipes/recipe1'), {
    authorName: 'Oma Baru', authorAvatar: null, updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(at(db, 'recipes/recipe1'), { authorName: 'Admin Palsu' }));
});

test('Hanya admin aktif dapat mengubah role orang lain dan verifikasi resep', async () => {
  await assertFails(updateDoc(at(signedIn('owner'), 'users/other'), { role: 'admin' }));
  await assertSucceeds(updateDoc(at(signedIn('admin'), 'users/other'), { role: 'creator' }));
  await assertFails(updateDoc(at(signedIn('owner'), 'recipes/recipe1'), { verified: true }));
  await assertSucceeds(updateDoc(at(signedIn('admin'), 'recipes/recipe1'), { verified: true }));
  await assertFails(updateDoc(at(signedIn('suspendedAdmin'), 'recipes/recipe1'), { verified: false }));
  // Pemilik tidak dapat mengubah isi resep terverifikasi tanpa mencabut verifikasi.
  await assertFails(updateDoc(at(signedIn('owner'), 'recipes/recipe1'), { title: 'Sup Diubah' }));
  await assertSucceeds(updateDoc(at(signedIn('owner'), 'recipes/recipe1'), { title: 'Sup Diubah', verified: false }));
  assert.equal((await getDoc(at(guest(), 'recipes/recipe1'))).data().verified, false);
});

test('Resep baru wajib belum terverifikasi dan penghitung awal nol', async () => {
  const db = signedIn('owner');
  await assertSucceeds(setDoc(at(db, 'recipes/valid'), recipe()));
  for (const invalid of [
    { verified: true }, { verified: null },
    { likesCount: 1 }, { likesCount: -1 },
    { recooksCount: 1 }, { recooksCount: -1 },
  ]) {
    await assertFails(setDoc(at(db, 'recipes/invalid'), { ...recipe(), ...invalid }));
  }
  for (const field of ['verified', 'likesCount', 'recooksCount']) {
    const missing = recipe();
    delete missing[field];
    await assertFails(setDoc(at(db, 'recipes/missing'), missing));
  }
});

test('Query terbaru dibatasi dan count pengikut tetap menghormati kepemilikan', async () => {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const batch = writeBatch(db);
    for (let i = 0; i < 40; i++) {
      batch.set(at(db, `notifications/n${i}`), {
        recipientId: 'owner', actorId: 'other', recipeId: 'recipe1',
        kind: 'like', title: 'Sup Ayam', seen: i < 35, createdAt: new Date(1000 + i),
      });
    }
    for (let i = 0; i < 25; i++) {
      batch.set(at(db, `recipes/recipe1/comments/c${i}`), {
        authorId: `user${i}`, authorName: 'Koki', text: 'Enak', rating: 5,
        createdAt: new Date(1000 + i),
      });
    }
    for (let i = 0; i < 8; i++) {
      batch.set(at(db, `follows/user${i}__owner`), {
        followerId: `user${i}`, followingId: 'owner', createdAt: new Date(),
      });
    }
    await batch.commit();
  });
  const owner = signedIn('owner');
  const recent = await getDocs(query(collection(owner, 'notifications'),
    where('recipientId', '==', 'owner'), orderBy('createdAt', 'desc'), limit(30)));
  assert.equal(recent.size, 30);
  assert.equal(recent.docs[0].id, 'n39');
  assert.equal(recent.docs[29].id, 'n10');
  const unread = await getDocs(query(collection(owner, 'notifications'),
    where('recipientId', '==', 'owner'), where('seen', '==', false), limit(1)));
  assert.equal(unread.size, 1);
  assert.equal(unread.docs[0].data().seen, false);
  const comments = await getDocs(query(collection(guest(), 'recipes/recipe1/comments'),
    orderBy('createdAt', 'desc'), limit(20)));
  assert.equal(comments.size, 20);
  assert.equal(comments.docs[0].id, 'c24');
  assert.equal(comments.docs[19].id, 'c5');
  const followers = query(collection(owner, 'follows'), where('followingId', '==', 'owner'));
  assert.equal((await getCountFromServer(followers)).data().count, 8);
  await assertFails(getCountFromServer(query(collection(signedIn('other'), 'follows'),
    where('followingId', '==', 'owner'))));
});
