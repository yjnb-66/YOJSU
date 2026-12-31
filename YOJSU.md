# YOJSU 定制说明

YOJSU 是 [FinaSU](https://github.com/LyraVoid/FinaSU)（基于 KernelSU）的个人定制分支，
只改了品牌、包名与**专属管理器签名**，其余功能保持上游原样。

## 已做的改动

| 项目 | 改动 |
| --- | --- |
| 应用名 | `FinaSU` → `YOJSU`（PR 构建为 `YOJSU PR`） |
| 包名（applicationId） | `me.yuki.fina` → `yojyu.ovo`（PR 构建 `yojyu.ovo.pr`） |
| 内核管理器包名 | `KSU_MANAGER_PACKAGE := yojyu.ovo`，内核只认这个包作为管理器 |
| 专属签名 | 新生成 RSA-2048 签名证书，内核默认信任槽指向它（见下） |
| 预设管理器 | `KSU_PRESET_MANAGER_MASK := 0x00`，不再内置任何第三方管理器签名 |
| 桌面/类名 | `FinasuManagerGate` → `YojsuManagerGate`，相关资源 ID、文档同步改名 |

## 专属签名（私钥）

密钥**不随仓库分发**，需要配置成仓库的 Actions Secrets：

| Secret | 值 |
| --- | --- |
| `KEYSTORE` | `yojsu-release.jks` 的 base64（`base64 -w0 yojsu-release.jks`） |
| `KEYSTORE_PASSWORD` | keystore 密码（见交付包里的 `storepass.txt`） |
| `KEY_ALIAS` | `yojsu` |
| `KEY_PASSWORD` | 与 `KEYSTORE_PASSWORD` 相同 |

证书信息（已写进 `kernel/Kbuild` 的默认值）：

- alias：`yojsu`
- 别名 DN：`CN=YOJSU, OU=YOJSU, O=YOJSU, L=YOJSU, ST=YOJSU, C=CN`
- 证书 DER 长度：`0x0364`（868 字节）
- 证书 SHA-256：`cf716a5fdbee9f61498a65d925a8ad8a00e85eb2c7834f4fa9f534b5e772d077`
- 有效期：2026-12-31 ~ 2056-12-23（10950 天）

内核在 `kernel/Kbuild` 里默认：

```make
KSU_EXPECTED_SIZE := 0x0364
KSU_EXPECTED_HASH := cf716a5fdbee9f61498a65d925a8ad8a00e85eb2c7834f4fa9f534b5e772d077
KSU_MANAGER_PACKAGE := yojyu.ovo
```

也就是说：**只有用这把私钥签出来的 `yojyu.ovo` 管理器 APK 会被内核当成管理器**。
（上游 FinaSU 的签名只作为“可识别但未授权”的候选保留在 `apk_sign.c` 中，
`KSU_PRESET_MANAGER_MASK` 默认 `0x00`，不编译任何第三方管理器。）

## KMI（内核模块接口）

内核模块按 KMI 编译，工作流里默认构建以下 9 个：

```
android12-5.10  android13-5.10  android13-5.15  android14-5.15  android14-6.1
android15-6.6   android16-6.12  android17-6.18-kg5  android17-6.18-kg6
```

设备 KMI 用 `uname -r` 或管理器里的“当前设备 KMI”查看，例如：

```
6.6.30-android15-8-g1234abcd → android15-6.6
```

产物 `manager` 工件里的 APK 已内嵌全部 KMI 的 `kernelsu.ko` + `nomount.ko`；
如果只要单个 KMI，可在本地用 `KMIS="android15-6.6" ./build.sh lkm` 构建，
或改 `.github/workflows/build-lkm.yml` 的 matrix 后重新跑工作流。

## 用 GitHub Actions 构建

推送到 `master` 会自动触发 `Build Manager`，也可以手动触发：

1. 仓库 → Actions → **Build Manager** → *Run workflow*。
2. 跑完后从该次运行下载 `manager` 工件，里面的 `YOJSU_*.apk` 就是已签名、已内嵌全部
   组件的安装包。
3. 打 tag 推送（`git tag v1.x.x && git push --tags`）会走 `Release` 工作流，把 APK 与
   内核包挂到 Releases。

`build-manager.yml` 里的 release 路径会 `test -n "$PROD_KEYSTORE"`，所以上面的 Secrets
必须配置好，否则构建会在签名步骤失败。
