# Fin2Life: what to enter in Play Console

Copy and paste from here. Question wording can change, so if a question does not match, stop and check.
Prepared 2026-12-20.

## 1. Create app

| Field | Enter |
|---|---|
| App name | Fin2Life: Financial Tracker |
| Package name (if asked) | com.tsverse.financialtracker |
| Default language | English (India) |
| App or game | App |
| Free or paid | Free |
| Contact email | tsverse.ai@gmail.com |

## 2. Store listing

**Short description**

<!-- short -->
Track spending from bank SMS, budgets, bills and goals. Data stays on your phone
<!-- /short -->

**Full description**

<!-- full -->
Know your money, without typing every payment.

Fin2Life is a personal money app made for India. With your permission, it finds payments in your bank SMS and UPI app notifications, shows what is safe to spend today, and helps you plan for bills and goals. Your data stays on your phone.

HOW IT WORKS
1. Enter your monthly income. There is no account to create.
2. Allow SMS access if you want payments to come in by themselves.
3. Check each payment in your inbox, then add it or ignore it.
4. See what came in, what went out and what is safe to spend.

EVERY DAY
• Safe to spend: one number for today, from your income, spending and bills
• Automatic payments: UPI, card, NEFT and salary messages from your bank
• Payment screenshots: share one and Fin2Life reads the amount and name
• Bank accounts, cards, cash and wallets, with your own categories

STAY IN CONTROL
• Budgets for each category
• Bills, EMIs, rent and subscriptions, with what is due soon
• Spending calendar: every day coloured by how much you spent
• Impulse Jail: make a want wait before you buy it
• Badges for good money habits

SEE THE BIG PICTURE (PRO)
• Wealth: stocks, funds, gold and property, with your net worth
• Goals: save for a trip, a house or retirement
• Debts and loans with payoff plans, and insurance renewals
• Insights, trends and month comparisons
• Financial health, check-up and income tax estimate
• Import bank statements (CSV, Excel, PDF) and broker holdings

PRIVATE BY DESIGN
• Stored encrypted on your phone
• No account, no ads and no tracking
• We have no server that receives your money details
• App lock with fingerprint, face or phone PIN
• Encrypted backup, locked with your password

WHY FIN2LIFE ASKS FOR SMS ACCESS
Fin2Life reads messages from banks and payment services to find your payments. This happens on your phone, and the messages are never sent anywhere. Messages from phone numbers are not read. SMS access is optional: without it, you can still add payments yourself.

FREE AND PRO
Free includes 30 automatic payments a month, 3 accounts, 3 budgets, 5 bills, calculators, app lock, manual backup and CSV export. Pro removes the limits and adds the features marked above. Choose monthly, yearly or a one-time payment. Subscriptions renew until you cancel them in Google Play.

Fin2Life never asks for your bank password, UPI PIN or OTP, and it cannot move your money. It shows your own numbers and estimates. It does not give financial, tax or investment advice.

Questions or ideas? tsverse.ai@gmail.com
<!-- /full -->

**Pictures**

| What | File |
|---|---|
| App icon (512 × 512) | `store/play-icon-512.png` |
| Feature graphic (1024 × 500) | `store/feature-graphic-1024x500.png` |
| Phone screenshots (2 to 8; aim for 6) | Upload the 6 pictures in `store/play-store-ready/`, in number order |

**Store settings:** category **Finance**, website `https://sites.google.com/view/tsverse/home`

## 3. App content: the short forms

| Form | Answer |
|---|---|
| Privacy policy | https://sites.google.com/view/tsverse/home/fin2life/privacy-policy |
| Ads | No, my app does not contain ads |
| App access | All functionality is available without special access (there is no sign-in). If it asks about paid features, say: "Pro features are unlocked with a Google Play purchase. SMS capture works in the free version." |
| Target age | 18 and over only |
| News app | No |
| Government app | No |
| Health features | None |
| Advertising ID | No |

**Content rating:** choose the category for utility or other apps (not a game, not social). Answer **No** to violence, sexual content, bad language, drugs, gambling, users talking to each other and sharing location. If it asks about digital purchases, answer **Yes**.

## 4. Data safety

The SMS, payments and other money details are handled only on the phone, so under Google's rules they are **not** "collected". One thing does leave the phone: Google's ML Kit, which reads screenshots, sends Google some technical details.

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **Yes** |
| Is all collected data encrypted in transit? | **Yes** |
| Do you provide a way for users to request deletion? | **No** (we hold no data; the technical details go to Google) |
| Can users create an account? | **No** |

Tick only these two data types:

| Data type | Collected | Shared | Required or optional | Purpose |
|---|---|---|---|---|
| App info and performance → **Diagnostics** | Yes | No | Required | Analytics |
| **Device or other IDs** | Yes | No | Required | Analytics |

Do **not** tick SMS, financial info, photos or files: they are not sent off the phone by the app.
Google Drive backup is not ticked because the user starts it, it goes to their own Drive, and it is locked with their password.

Source: https://developers.google.com/ml-kit/android-data-disclosure

## 5. SMS permission declaration

**Core functionality:** choose **SMS-based money management**. If the wording is different, pick the option about money management or budgeting. Do not choose "Default SMS handler".

**Why the app needs it**

<!-- sms -->
Fin2Life is a personal money manager. Its main feature is recording the user's income and expenses automatically from transaction SMS sent by banks and payment services.

READ_SMS is used only for this. The app reads messages from sender IDs made of letters (such as AX-HDFCBK), finds the amount, date, account ending and payee, and places the payment in a review inbox. The user adds or ignores each one. Messages from phone numbers are skipped.

All reading happens on the device. SMS content is never uploaded, shared or sold, and the app has no server that receives user data. The app does not send, change or delete SMS.

The app explains this before asking. Access is optional, the user chooses how far back to read, and it can be turned off in Android settings at any time. There is no other way to record bank transactions automatically on the device, because many payments, such as card, NEFT and salary, are reported to the customer by SMS.
<!-- /sms -->

**Instructions for review** (the real form has one box, 500 characters at most; this is the text to use)

```
READ_SMS is used only to record income and spending from bank SMS. SMS are read on the phone and never uploaded. Personal messages are skipped.

No sign-in is needed.
1. Skip the welcome screens. Enter any name and income, then tap Next, Next, Finish.
2. Tap the inbox icon at the top right of Home.
3. Tap Allow SMS access and accept.
4. Choose how far back to read.
5. Add or ignore each payment. Added ones show in Money.
The phone needs a bank transaction SMS. See the video.
```

**Steps for the reviewer** (longer version, if Google asks for more)

<!-- steps -->
1. Open the app and tap Skip on the welcome screens.
2. Enter any name and monthly income, then tap Next, Next and Finish. No sign-in is needed.
3. Tap the inbox icon at the top right of Home.
4. Read "Record payments from bank SMS", tap Allow SMS access and accept.
5. Choose how far back to read.
6. Payments found in bank SMS appear in the inbox. Add or ignore each one. Added payments appear in the Money tab.
A test phone needs at least one bank transaction SMS. The video shows the full flow.
<!-- /steps -->

**Video:** a YouTube link set to **Unlisted**. About 1 minute:

1. Open the app for the first time and show Home.
2. Open the inbox. Stop for 3 seconds on the card that explains SMS access.
3. Tap Allow SMS access and accept Android's question.
4. Choose how far back to read.
5. Show payments appearing. Add one and ignore one.
6. Open Money and show the payment you added.
7. Open Profile → Privacy policy.

Use the Play Store look: leave **Pretend Pro** off and do not open the Developer page.
Hide names, account numbers and real balances, or use a phone with only a few small payments.

## 6. Financial features declaration

Fin2Life only tracks. It does not lend, take payments for others, trade, sell insurance or give advice.

- If there is an **Other** option with a box to explain, choose it and paste:

<!-- fin -->
Personal budgeting and expense tracking only. Users record their own income, spending, bills, savings goals and the value of things they own. The app does not offer loans, payments, money transfer, trading, insurance sales or financial advice, and it does not connect to bank accounts.
<!-- /fin -->

- If there is no such box, choose **My app doesn't provide any financial features**.
- Do **not** tick loans, banking, payments, stock trading, insurance or advice.

Google's help page does not say which option a budgeting app should use, so this is our best reading. Send Claude a screenshot if unsure.

## 7. Upload to internal testing

1. Testing → Internal testing → Testers: make a list with your own Gmail address.
2. Create new release and upload `mobile/build/app/outputs/bundle/release/app-release.aab`.
3. Accept **Play App Signing**.
4. Release name: `1.0.0 (1)`. Release notes: `First version of Fin2Life.`
5. Open the opt-in link on your phone and install from the Play Store.

## 8. Pro products (after the first upload)

The ids must match exactly.

| Product id | Type | Price |
|---|---|---|
| `pro_lifetime` | One-time product | ₹999 |
| `pro_yearly` | Subscription, renews yearly | ₹399 |
| `pro_monthly` | Subscription, renews monthly | ₹49 |

Make them active, and available in India only for now. Add your Gmail under Settings → License testing before you test buying.

## 9. Screenshots (done)

The 6 pictures are in `store/play-store-ready/`. They are the app's real screens with invented sample data.
To make them again after a design change: `python tools/make_store_screenshots.py`.
The edited SMS video is in the same folder on this PC only (not in Git).

The earlier plan, for reference:

Use sample data, not your real money. Light mode, no notifications showing. Turn Pretend Pro on only for Goals and Wealth.

| # | Screen | Caption |
|---|---|---|
| 1 | Home | Know what is safe to spend |
| 2 | Inbox with payments | Payments come in by themselves |
| 3 | Spending calendar | See every day at a glance |
| 4 | Bills & recurring | Never forget a bill |
| 5 | Goals | Save for what matters (Pro) |
| 6 | Wealth | Everything you own and owe (Pro) |
