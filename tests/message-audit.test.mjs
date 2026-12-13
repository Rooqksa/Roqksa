import test from 'node:test';
import assert from 'node:assert/strict';
import { handleMessageAudit } from '../cloudflare/message-audit.js';

const str = stringValue => ({stringValue});
const doc = (name, fields = {}) => ({name, fields});
const memberIds = (...ids) => ({arrayValue: {values: ids.map(str)}});

function fake() {
  const events = [];
  const queries = [];
  const dirs = {
    'publicProfiles/target': doc('publicProfiles/target', {displayName: str('Target')}),
    'directConversations/c1': doc('directConversations/c1', {memberIds: memberIds('target', 'peer')}),
    'directConversations/c2': doc('directConversations/c2', {memberIds: memberIds('other', 'peer')}),
  };
  return {
    events, queries,
    read: async path => dirs[path],
    auditQuery: async (path, query) => {
      queries.push({path, query});
      if (path === 'directConversations/c1') {
        return [doc(path + '/messages/msg1', {senderId: str('peer'), text: str('sample')})];
      }
      return query.from[0].collectionId === 'directConversations' ? [dirs['directConversations/c1']] : [];
    },
    auditProfiles: async () => new Map([['peer', doc('publicProfiles/peer', {displayName: str('Peer')})]]),
    documentName: path => path,
    write: (path, _, fields) => ({path, fields}),
    commit: async writes => events.push(...writes),
  };
}
const resolve = async () => ({uid: 'target'});

test('non-owner requests cannot inspect any user or message', async () => {
  const db = fake();
  for (const action of ['conversations', 'messages']) {
    await assert.rejects(handleMessageAudit(action, 'staff', {reason:'test'}, db, resolve, false), {status:403});
  }
  assert.equal(db.queries.length, 0);
  assert.equal(db.events.length, 0);
});

test('the owner can review incoming and outgoing contexts only within the selected account', async () => {
  const db = fake();
  const history = await handleMessageAudit('conversations', 'owner', {memberId:'12345678', reason:'report review'}, db, resolve, true);
  assert.equal(history.conversations[0].people[0].name, 'Peer');
  assert.equal(db.queries[0].query.where.fieldFilter.value.stringValue, 'target');
  assert.equal(db.events[0].fields.reason, undefined);
  assert.equal(db.events[1].fields.reason.stringValue, 'report review');
  const params = {uid:'target', id:'c1', group:'directConversations', reason:'report review'};
  await assert.rejects(handleMessageAudit('messages', 'owner', {...params,id:'c2'}, db, resolve, true), {status:404});
  await assert.rejects(handleMessageAudit('messages', 'owner', {...params,id:'evil\\messages'}, db, resolve, true), {status:400});
  const page = await handleMessageAudit('messages', 'owner', params, db, resolve, true);
  assert.equal(page.messages[0].sender.uid, 'peer');
  assert.equal(page.messages[0].text, 'sample');
  assert.equal(db.events[2].fields.action.stringValue, 'reviewMemberMessages');
  assert.equal(db.events[3].fields.conversation.stringValue, 'directConversations/c1');
});

test('no message content is released if its inspection cannot be logged', async () => {
  const db = fake();
  db.commit = async () => { throw new Error('audit failed'); };
  await assert.rejects(handleMessageAudit('messages', 'owner', {
    uid:'target', id:'c1', group:'directConversations', reason:'review',
  }, db, resolve, true), /audit failed/);
});
