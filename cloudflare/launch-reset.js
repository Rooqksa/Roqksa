const stages = [
  { collection: 'users', fields: ['vipLevel'] },
  { collection: 'publicProfiles', fields: ['vipLevel'] },
  { collection: 'wallets', fields: ['coins'] },
  { collection: 'rooms', fields: ['level'] },
  { collection: 'tribes', fields: ['level'] },
];

const resetPath = 'ownerAudit/launch-reset-v1';
const confirmation = 'تصفير عند التدشين';
const pageSize = 80;
const integer = (value) => ({integerValue: String(value)});
const string = (value) => ({stringValue: value});
const fail = (message, status) => {
  throw Object.assign(new Error(message), {status});
};

function readState(doc) {
  if (!doc) return {status: 'ready', stage: 0, processed: 0, cursor: ''};
  const fields = doc.fields ?? {};
  const stage = Number(fields.stage?.integerValue);
  const processed = Number(fields.processed?.integerValue);
  const cursor = fields.cursor?.stringValue;
  if (!Number.isInteger(stage) || stage < 0 || stage > stages.length ||
      !Number.isSafeInteger(processed) || processed < 0 || typeof cursor !== 'string') {
    fail('تعذر قراءة حالة التصفير.', 409);
  }
  return {status: stage === stages.length ? 'completed' : 'running', stage, processed, cursor};
}

const publicState = ({status, stage, processed}) => ({status, stage, processed});

export async function handleLaunchReset(actor, body, store) {
  if (actor?.roqksaOwner !== true || !actor.sub) fail('هذه الصلاحية للمالك فقط.', 403);
  const action = body?.action;
  if (!['status', 'start', 'advance'].includes(action)) fail('طلب التصفير غير صالح.', 400);

  const doc = await store.read(resetPath);
  const state = readState(doc);
  if (action === 'status') return publicState(state);

  if (action === 'start') {
    if (body.confirmation !== confirmation) fail('أكّد عبارة التصفير أولاً.', 400);
    if (doc) return publicState(state);
    await store.commit([{
      update: {name: store.name(resetPath), fields: {
        action: string('resetLaunchProgress'),
        actorUid: string(actor.sub),
        stage: integer(0),
        processed: integer(0),
        cursor: string(''),
      }},
      currentDocument: {exists: false},
      updateTransforms: [{fieldPath: 'createdAt', setToServerValue: 'REQUEST_TIME'}],
    }]);
    return {status: 'running', stage: 0, processed: 0};
  }

  if (state.status !== 'running') return publicState(state);
  const {collection, fields} = stages[state.stage];
  const documents = await store.page(collection, fields, state.cursor, pageSize);
  const completePage = documents.length < pageSize;
  const nextStage = state.stage + (completePage ? 1 : 0);
  const processed = state.processed + documents.length;
  const cursor = completePage ? '' : documents.at(-1).name;
  const writes = documents.map((item) => ({
    update: {
      name: item.name,
      fields: Object.fromEntries(fields.map((field) => [field, integer(0)])),
    },
    updateMask: {fieldPaths: fields},
    currentDocument: {updateTime: item.updateTime},
  }));
  writes.push({
    update: {name: doc.name, fields: {
      stage: integer(nextStage), processed: integer(processed), cursor: string(cursor),
    }},
    updateMask: {fieldPaths: ['stage', 'processed', 'cursor']},
    currentDocument: {updateTime: doc.updateTime},
    updateTransforms: [{
      fieldPath: nextStage === stages.length ? 'completedAt' : 'updatedAt',
      setToServerValue: 'REQUEST_TIME',
    }],
  });
  // Progress and this page commit together, so a dropped response can be resumed.
  await store.commit(writes);
  return {status: nextStage === stages.length ? 'completed' : 'running', stage: nextStage, processed};
}

export function launchResetStore(projectId, token, fetchImpl = fetch) {
  const parent = `projects/${projectId}/databases/(default)/documents`;
  const root = `https://firestore.googleapis.com/v1/${parent}`;
  const headers = {authorization: `Bearer ${token}`, 'content-type': 'application/json'};
  const readError = () => fail('تعذر تحميل حالة التصفير.', 503);
  return {
    name: (path) => parent + '/' + path,
    async read(path) {
      const result = await fetchImpl(root + '/' + path, {headers});
      if (result.status === 404) return null;
      if (!result.ok) readError();
      return result.json();
    },
    async page(collection, fields, cursor, limit) {
      const result = await fetchImpl(root + ':runQuery', {
        method: 'POST', headers,
        body: JSON.stringify({structuredQuery: {
          from: [{collectionId: collection}],
          select: {fields: fields.map((fieldPath) => ({fieldPath}))},
          orderBy: [{field: {fieldPath: '__name__'}, direction: 'ASCENDING'}],
          ...(cursor && {startAt: {values: [{referenceValue: cursor}], before: false}}),
          limit,
        }}),
      });
      if (!result.ok) readError();
      return (await result.json()).flatMap((item) => item.document ? [item.document] : []);
    },
    async commit(writes) {
      const result = await fetchImpl(root + ':commit', {
        method: 'POST', headers, body: JSON.stringify({writes}),
      });
      if (result.ok) return;
      const body = await result.json().catch(() => ({}));
      if (['ALREADY_EXISTS', 'FAILED_PRECONDITION', 'ABORTED', 'NOT_FOUND'].includes(body.error?.status)) {
        fail('تغيّرت البيانات أثناء التصفير. حدّث الحالة ثم تابع.', 409);
      }
      fail('تعذر حفظ دفعة التصفير. تقدر تتابع من آخر دفعة محفوظة.', 503);
    },
  };
}
