# خادم رموز Agora لمشروع Roqksa

هذا الخادم يصدر AccessToken2 لمستخدم Firebase المسجل فقط. لا تضع App Certificate داخل تطبيق Flutter أو مستودع Git.

## إعداد السرّ ونشر الدالة

من مجلد المشروع:

```bash
firebase functions:secrets:set AGORA_APP_CERTIFICATE
```

ألصق قيمة **Primary Certificate** في مطالبة الطرفية الخاصة بالأمر، ولا تضعها في ملف أو رسالة أو مستودع.

ثم:

```bash
cd functions
npm install
cd ..
firebase deploy --only functions:createAgoraRtcToken
```

قد يطلب Firebase تفعيل خطة Blaze وربط وسيلة دفع لنشر Cloud Functions. لا تنشر الدالة قبل مراجعة إعدادات الفوترة.

## الواجهة

الدالة callable باسم `createAgoraRtcToken`. يجب استدعاؤها من مستخدم مسجل الدخول، وتمرير `channelName`. تعيد `appId`, `channelName`, `uid`, `token`, و`expiresIn`.

## ملاحظات أمنية

- App ID معرّف عام؛ Primary Certificate سرّ خاص بالخادم.
- الرموز صالحة لمدة ساعة.
- كل UID ثابت للمستخدم المصادق عليه، ولا يقبل العميل UID اعتباطياً.
- هذه الدالة هي أساس إصدار الرمز فقط؛ لا تعني أن واجهة الغرف أو بث المايك قد تم ربطهما أو اختبارهُما بعد.

## نظام المعرّف الرقمي والأصدقاء

توجد دوال callable إضافية في `index.js`:

- `ensureMemberId`: تنشئ معرّفاً عشوائياً من 8 أرقام وتحجزه في `memberIds/{memberId}` داخل معاملة Firestore لمنع التكرار.
- `sendFriendRequest`: تستقبل المعرّف الرقمي فقط وتنشئ طلباً موجهاً إلى صاحب الحساب.
- `respondFriendRequest`: لا تسمح إلا للمستلم بقبول الطلب أو رفضه. القبول ينشئ سجلّي صداقة متطابقين.
- `removeFriend`: تحذف سجلي الصداقة للطرفين.

تُدار سجلات المعرّفات وطلبات الصداقة والصداقة من الخادم باستخدام Admin SDK؛ لا يملك تطبيق الهاتف صلاحية كتابة هذه السجلات مباشرة. يلزم نشر الدوال وقواعد Firestore والفهارس قبل أن تعمل الميزة على النسخة الحية.

للنشر بعد مراجعة إعدادات Firebase والفوترة:
```bash
firebase deploy --only functions:ensureMemberId,functions:sendFriendRequest,functions:respondFriendRequest,functions:removeFriend,firestore:rules,firestore:indexes
```
