-- Author: Anu Nyamdorj
-- Project: Vita Health, CS-UY 3083
-- Milestone 4: demo login accounts for the seeded patients and doctors
--
-- Every seeded patient and doctor gets an account so the app can be tried right away.
-- Sign in with the email from seed_data.sql and the demo password: VitaDemo2026!
-- Each hash below was made by the Flask app's hashing function (scrypt, with its own
-- random salt), so the same password still gives a different hash for every account.
-- Doctor 15 is left without an account so the doctor activation page can be tested with:
--   email kevin.brooks@vita-example.com, license TEST-MD-1015
--
-- Run after seed_data.sql, with the project database selected.

INSERT INTO Account (role, patient_id, doctor_id, password_hash)
VALUES
('patient', 1, NULL, 'scrypt:32768:8:1$K9rvagoFwwfpaN4w$be9c4b9bd88e833bad881f3f2c81eddb08dc70a513283e4d95dd3e7298b3c962b87437ba3719e79a3d1284fffddf13634b0fdce630cf7cb2de3d9c516a645ff3'),
('patient', 2, NULL, 'scrypt:32768:8:1$2VyNlpI473SRfTd9$0f00b94dae10d98f051f0c5c699acf6be19cbdfafda97dcdd37a03c0c9ad1745b376175105fee78d77567ed404cfb98294b74f64b764a4e36b74a1df026935f7'),
('patient', 3, NULL, 'scrypt:32768:8:1$PadedsSCyAxaBtHC$476b0e5750b507cf15976156d8b8785e017a8b11f122408dfe838e3b7187ebf91f2af9e1b42334064da3523eb6fc2c22a0a240162518404e58ba44ab31120e6e'),
('patient', 4, NULL, 'scrypt:32768:8:1$nlRYXZf0ec3KHqqL$41a9b20d11e6b0883c62ba56c52f1d429e1230d77417808c9590edec1817a185d07626f18df6b1da4b9cb759d0b72bce8ea7d6c15d513dbe92bbe29d9b46be02'),
('patient', 5, NULL, 'scrypt:32768:8:1$nzX2LCo4oXJYrmSs$163aa33daa677728e957b8aa3ea68a207b8fd22319d5a9c569d1a0f606de5e10ffea35a38c453683c22b7a4aa817ec78f585f5b7937ec503549c1751b679d068'),
('patient', 6, NULL, 'scrypt:32768:8:1$A1h61gMmQWkce3cr$ae417b203f66064924bef3d4ff1ad261baeffd78d08cf79a62b5e19b6dbf705c799540a7218601298282da6e880e25b146db92adf148241b73a3b8becfe5ecc3'),
('patient', 7, NULL, 'scrypt:32768:8:1$lOtQzRValN4sVWbB$373b3b64f404556a9c67775177bbd5fd8409001b006619e9710d1cb3f1754ed1b95457372f43577e392ba15961ecf5c6e0eee910bef602cd87b8a376526e64ee'),
('patient', 8, NULL, 'scrypt:32768:8:1$LtsRJQHZ3EjTOLno$2f1b07291f73127be22b7bef70848044a7f8aeccea116730cfa691c5d256a4dc5009a665355fdda2f685e2d26dd023e9676c20b99acbf853cfcd9372a87de765'),
('patient', 9, NULL, 'scrypt:32768:8:1$gwgClV2fRd9duPK2$e3036bd2270a500097e957eccb96996795834100e1cb18510e8b907956f3e87ca8593a1734c99fff7d56e1b797282c89aabb81551bf5143885022d73ccd8d9bf'),
('patient', 10, NULL, 'scrypt:32768:8:1$HTbbDLEne03VCQKn$0c2f40aee4fdf5f29400838c1250784c7b7a9c4af1a8a263c93307fb68e457bf760f35a4244cf341e9f8b302f86aedc9be25f315ad743c4720a88c1bacca7a2a'),
('patient', 11, NULL, 'scrypt:32768:8:1$ineGTv1nkkIBBIjp$3afe2313d97b320bbe2327f87da3883835b123a73401cfe0e43238af2a6cdc9a86129f02b34652e5bb796cdf6af8d4bc298344600bb69d5a1f3191bdcd66c1a3'),
('patient', 12, NULL, 'scrypt:32768:8:1$ThfI7GRcCfGrarv3$21aa9f2978ca4bffcd627eda57a3fbeb362c27233b9e18aa75f1bb5b4f96df54a068b4507cc61dab33007128f1b7f0aa17978ebbb04a9979ac0349287890deae'),
('patient', 13, NULL, 'scrypt:32768:8:1$ZQwZba62gWpo8Eu2$d66805b955d63b36c8ebc22adac5d6829e21e58f0dbfbdac53f8b64e0f1fbc9204a5927d2e0b0028a6a57dce0f52f4b91267ce094b46c155c7d32db9b02529fa'),
('patient', 14, NULL, 'scrypt:32768:8:1$qIB9Zg97kKoXEvK2$48456db23d9ebbc09ed79d6ffe69fc1610868c8ad23be9fd7346f677855b1912ee8f6d331252943d841b34ffa79c83ca2c0e1706b894578a6b09d46f640fc926'),
('patient', 15, NULL, 'scrypt:32768:8:1$2ckbevd7KTPdrHyh$8a6b86e6f7acade3a0a54ca8b0b0c85705ec0e55200bb4dbf04f99a889af9a3f75c52df3959bb7b3400428177f40c0f73299da2faa2a919b2455e46f71b8f99a'),
('doctor', NULL, 1, 'scrypt:32768:8:1$5Za34Hkz1YYaUb9D$86b71c8ea6f3c24c0cee1aef2a01afc3c208e2f35849dfef25c51934012291222d64949a33f9357aeb0ce0ceb33d3a77d7f39450dc9b623db625ea879fd3ec46'),
('doctor', NULL, 2, 'scrypt:32768:8:1$GFaj2o2aY3LOvtHH$274da4a321ab26a2026c97858b2a568430e95d32e2dcf05a606d72f8b5478d6df84476eda70c96b5c562392e9d935a0758eba4d8ddf5e10d17b43ba899582a4d'),
('doctor', NULL, 3, 'scrypt:32768:8:1$isLk26JJfptgVblL$30aadc9512845ff30aa422e6d4dec188262414024c803299497f5d8b5770f0bacf7f8f1fddacab7ac3b895874c8b57f85ac9be47639e55359a608c1a33e49afa'),
('doctor', NULL, 4, 'scrypt:32768:8:1$p8m469mJKHgTuoU4$1be2a30d41dcc96bd16adc58bd95b76436df201f22e39ab28af8beae4c037b0cc5b0fa029a2e324f79746e861a9d2a840bb7fd55e4afe5a7161f1f9c6c0d53af'),
('doctor', NULL, 5, 'scrypt:32768:8:1$rxS4tr2cbJW7WLFh$8dab13e5fb32bc0d897ced2f35107415fd394bc49ee3f97a20b948c6275096e6529323b7524b83fbd0b3724dbc3bb3a95563b05e155528f72bf0c3677eea2728'),
('doctor', NULL, 6, 'scrypt:32768:8:1$R6OOGBmWVuTqy9yA$ac9700ad561a5b1c0b43449750019d24cd9a67a0a287e31ddebd795232aea7c6fa16cbac8a5476822d5ea58f1ece9b769a278004780b87c3cfc1c1099aaa0c5a'),
('doctor', NULL, 7, 'scrypt:32768:8:1$4Jdjozq7UTELC33w$d7b37c720e8a341b24dc679245a794f0c7f3c618a420f86934e98662bba72a3606a17b3419ec2f6c540ffd5bbf87521c375b9e5b8ec011d59833a8150f015199'),
('doctor', NULL, 8, 'scrypt:32768:8:1$7V8HzMDsryhgMCiC$4cd62e99d1c4ab3bce18aebf5dba8b86570f5e8f35e37f3fff6e625acfbb382eec494f6d7a38ffa7fb4b7fd11f3102e9dac1c618b10f2023c9eb2853bbdc8200'),
('doctor', NULL, 9, 'scrypt:32768:8:1$SlZATujlL16Gezcq$7b738fbc5821d3a8857f734f6ddabbd77cb682f3521188044b7d895061169c8776e4044af1c04eab9ad4f4146ba0ed1ad2a0e31699824a7028fa57ac48e70e24'),
('doctor', NULL, 10, 'scrypt:32768:8:1$N19pw24YUhpMjWUF$3134db14991a82fefb21409da96e2edfacaa8d8e589caced97fc41ae45d80ba33f73047aac88c2d5cf2675ebd75eb46a01dd0042c90a5c99fbdd8453140af1dc'),
('doctor', NULL, 11, 'scrypt:32768:8:1$YMlumgLyzxUMWlmE$d3d62f0675336c17173e7e92f5ee8a48391d2e82e95cdee848043f3eebd395a47bb3133797ab03ba5234d7c6feecee2789bde0f8f340a5356ec2fe542e0e79f4'),
('doctor', NULL, 12, 'scrypt:32768:8:1$gFvZvK3TyYuaPTHH$f6249fc5c316e22a70aa85261dfce4e800afc73b21a4ce8acd5362f39625ec9bcba933196e59f4830a067d82b55a80830943a7886c408f34a5d27278a7c3a270'),
('doctor', NULL, 13, 'scrypt:32768:8:1$KY4O3PIj8FE7w23B$6264f0539d7088a4ef0acf61f56c945667c30f9ed695ed7de4cae14e954a93fe15c286065d868a47653605146f8d38795839fadb79f6dab5cad304a6872f07ff'),
('doctor', NULL, 14, 'scrypt:32768:8:1$EEHV4ySKOWs11H5W$33876b12642691fe138fcf5ed20fcefb713aef22eff3a0cb5b9548257022d43646a7763b9a3199c2d5dc6984e3e14649475a6e3d62edc2242d00b86d51335f5d');
