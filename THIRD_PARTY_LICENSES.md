# Third-party licenses

This list was built on 2026-12-12.

The Swift package rows come from `QampanionCore/Package.swift` and from the pins in `Qampanion.xcworkspace/xcshareddata/swiftpm/Package.resolved`. Xcode recreates the other resolve files, so the public repository does not track them.

The tool rows come from `QampanionCore/Sources/QampanionCore/Environments.swift` and from `QampanionSystemUtilitiesManager.swift`.

Each Swift package license is the root LICENSE file at the pinned revision. The check used the GitHub API. A package can also carry other license files inside it. Those files are not separate rows.

Two pins differ. swift-log is 1.6.4 in the Xcode resolve and 1.18.0 in the QampanionCore resolve. swift-system is 1.6.3 in the Xcode resolve and 1.9.0 in the QampanionCore resolve.

The xcodeproj resolve file does not list Mockable, swift-issue-reporting, swift-syntax, or xctest-dynamic-overlay. The workspace resolve file does.

Linked into the app means the Xcode project or QampanionCore names the package as a direct product, or as a direct library dependency of one. Pinned by the app build means the package is in a resolve file, and this list does not prove that the app binary links it. Downloaded at run time means the app downloads the item when you install dependencies. The app does not ship that item inside the binary.

The Android SDK license name comes from `uses-license` in [repository2-1.xml](https://dl.google.com/android/repository/repository2-1.xml). The zip size of `commandlinetools-mac-14742923_latest.zip` matches the entry for cmdline-tools 20.0. That zip has `NOTICE.txt` and no LICENSE file.

| Name | Version | License | Where it is used | Link |
| --- | --- | --- | --- | --- |
| async-http-client | 1.30.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/swift-server/async-http-client/blob/c464bf94eac4273cad7424307a5dc7e44e361905/LICENSE.txt |
| EventSource | 1.4.1 | MIT | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/mattt/eventsource/blob/a3a85a85214caf642abaa96ae664e4c772a59f6e/LICENSE.md |
| Hummingbird | 2.21.1 | Apache-2.0 | Linked into QampanionMCP. The app copies that tool into the bundle. | https://github.com/hummingbird-project/hummingbird/blob/d1ce7bbd2f1b17f22031ca4c0daeb39eff07a92e/LICENSE.txt |
| MCP Swift SDK | 0.12.0 | Apache-2.0 and MIT | Linked into QampanionMCP (product MCP). The app copies that tool into the bundle. The LICENSE file at this pin says new code is Apache-2.0 and some older contributions stay under MIT. | https://github.com/modelcontextprotocol/swift-sdk/blob/6132fd4b5b4217ce4717c4775e4607f5c3120129/LICENSE |
| Mockable | 0.6.5 | MIT | Linked into the app through QampanionCore. Direct dependency in Package.swift. Not listed in the xcodeproj Package.resolved file. | https://github.com/Kolos65/Mockable/blob/274f1cd6e982cd51aef227d7e7c45ddf4ce3f191/LICENSE |
| Sparkle | 2.9.4 | MIT | Linked into the app. Direct product of the Qampanion target. | https://github.com/sparkle-project/Sparkle/blob/b6496a74a087257ef5e6da1c5b29a447a60f5bd7/LICENSE |
| swift-algorithms | 1.2.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-algorithms/blob/87e50f483c54e6efd60e885f7f5aa946cee68023/LICENSE.txt |
| swift-argument-parser | 1.7.0 | Apache-2.0 | Linked into QampanionCLI and QampanionMCP. The app copies both tools into the bundle. | https://github.com/apple/swift-argument-parser/blob/c5d11a805e765f52ba34ec7284bd4fcd6ba68615/LICENSE.txt |
| swift-asn1 | 1.7.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-asn1/blob/a9a5efd40eaf558a2bcd48d64b1d1646be686008/LICENSE.txt |
| swift-async-algorithms | 1.1.3 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-async-algorithms/blob/9d349bcc328ac3c31ce40e746b5882742a0d1272/LICENSE.txt |
| swift-atomics | 1.3.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-atomics/blob/b601256eab081c0f92f059e12818ac1d4f178ff7/LICENSE.txt |
| swift-certificates | 1.19.4 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-certificates/blob/449dbbecd0f31e82b510ada227ca152caa8b5e98/LICENSE.txt |
| swift-collections | 1.4.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-collections/blob/8d9834a6189db730f6264db7556a7ffb751e99ee/LICENSE.txt |
| swift-configuration | 1.2.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-configuration/blob/be76c4ad929eb6c4bcaf3351799f2adf9e6848a9/LICENSE.txt |
| swift-crypto | 4.5.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-crypto/blob/47d3869a7291f085c1fb9fb1e6d3b97a793f45c6/LICENSE.txt |
| swift-distributed-tracing | 1.4.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-distributed-tracing/blob/dc4030184203ffafbb2ec614352487235d747fe0/LICENSE.txt |
| swift-http-structured-headers | 1.7.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-http-structured-headers/blob/933538faa42c432d385f02e07df0ace7c5ecfc47/LICENSE.txt |
| swift-http-types | 1.6.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-http-types/blob/db774a277f60063a32d854f2980299caf06da041/LICENSE.txt |
| swift-issue-reporting | 2.1.2 | MIT | Linked into the app through xctest-dynamic-overlay. Not listed in the xcodeproj Package.resolved file. | https://github.com/pointfreeco/swift-issue-reporting/blob/b23bb4493c439d3e05152bc167014235ba3d47fc/LICENSE |
| swift-log | 1.18.0 | Apache-2.0 | Linked into QampanionCore when you build that package alone. QampanionCore/Package.resolved pins this version. The Xcode app build uses 1.6.4. | https://github.com/apple/swift-log/blob/a8e21d20ba39cdcbd148faf0ea78c7c28206449c/LICENSE.txt |
| swift-log | 1.6.4 | Apache-2.0 | Linked into the app and into QampanionCLI. Direct product Logging. This is the Xcode resolve. | https://github.com/apple/swift-log/blob/ce592ae52f982c847a4efc0dd881cc9eb32d29f2/LICENSE.txt |
| swift-metrics | 2.11.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-metrics/blob/087e8074afa97040c3b870c8664fe5482fb87cc4/LICENSE.txt |
| swift-nio | 2.96.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-nio/blob/b31565862a8f39866af50bc6676160d8dda7de35/LICENSE.txt |
| swift-nio-extras | 1.34.3 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-nio-extras/blob/88a51340f59cf181ebde888bd1b749296b3ec029/LICENSE.txt |
| swift-nio-http2 | 1.45.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-nio-http2/blob/45bdf670248be5f16ec0340e125dca285536f0fb/LICENSE.txt |
| swift-nio-ssl | 2.37.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-nio-ssl/blob/3f337058ccd7243c4cac7911477d8ad4c598d4da/LICENSE.txt |
| swift-nio-transport-services | 1.28.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-nio-transport-services/blob/67787bb645a5e67d2edcdfbe48a216cc549222d5/LICENSE.txt |
| swift-numerics | 1.1.1 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-numerics/blob/0c0290ff6b24942dadb83a929ffaaa1481df04a2/LICENSE.txt |
| swift-service-context | 1.3.0 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. | https://github.com/apple/swift-service-context/blob/d0997351b0c7779017f88e7a93bc30a1878d7f29/LICENSE.txt |
| swift-service-lifecycle | 2.10.1 | Apache-2.0 | Linked into QampanionMCP (ServiceLifecycle and UnixSignals). The app copies that tool into the bundle. | https://github.com/swift-server/swift-service-lifecycle/blob/89888196dd79c61c50bca9a103d8114f32e1e598/LICENSE.txt |
| swift-subprocess | 1.0.3 | Apache-2.0 | Linked into the app through QampanionCore. Direct dependency in Package.swift. | https://github.com/swiftlang/swift-subprocess/blob/dda3085728cb1601941269d1a0c152718ea98715/LICENSE |
| swift-syntax | 603.0.2 | Apache-2.0 | Build time only. Mockable uses it for the macro. Not linked into the app at run time. Not listed in the xcodeproj Package.resolved file. | https://github.com/swiftlang/swift-syntax/blob/79e4b74a295b6eb74a8b585e3a39d29e70c1dbd1/LICENSE.txt |
| swift-system | 1.6.3 | Apache-2.0 | Pinned by the app build. Transitive. This list does not prove that the app binary links it. This is the Xcode resolve. | https://github.com/apple/swift-system/blob/395a77f0aa927f0ff73941d7ac35f2b46d47c9db/LICENSE.txt |
| swift-system | 1.9.0 | Apache-2.0 | Pinned by QampanionCore/Package.resolved. Transitive. This list does not prove that a package build links it. The Xcode app build uses 1.6.3. | https://github.com/apple/swift-system/blob/640e5755b5826f4437eaeedd366fd776737db62c/LICENSE.txt |
| xctest-dynamic-overlay | 1.13.1 | MIT | Linked into the app through Mockable (product IssueReporting). Not listed in the xcodeproj Package.resolved file. | https://github.com/pointfreeco/xctest-dynamic-overlay/blob/d9308ad679143c26a30dec52daefe82f54af2b82/LICENSE |
| Yams | 6.3.0 | MIT | Linked into the app through QampanionCore. Direct dependency in Package.swift. | https://github.com/jpsim/Yams/blob/a2bfbce1e81b25c497111762e8082d1062c9cee0/LICENSE |
| AXe | 2.1.0 | GPL-3.0-only | Downloaded at run time. Not linked into the app. | https://github.com/cameroncooke/AXe/blob/v2.1.0/LICENSE |
| Eclipse Temurin (OpenJDK) | 21.0.13.1+2 | GPL-2.0-only with Classpath Exception and OpenJDK Assembly Exception | Downloaded at run time. Not linked into the app. The binary repository has no LICENSE file. The license text is in adoptium/jdk21u at tag jdk-21.0.13.1+2. | https://github.com/adoptium/jdk21u/blob/jdk-21.0.13.1%2B2/LICENSE |
| Android SDK Command-line Tools | 20.0 | Android SDK License Agreement | Downloaded at run time. Not linked into the app. The zip is commandlinetools-mac-14742923_latest.zip. It also provides sdkmanager. | https://developer.android.com/studio/terms |
| Android SDK Command-line Tools | 20.0 | Android SDK License Agreement | Downloaded at run time by sdkmanager (cmdline-tools;20.0). Not linked into the app. | https://developer.android.com/studio/terms |
| Android SDK Build-Tools | 34.0.0 | Android SDK License Agreement | Downloaded at run time by sdkmanager (build-tools;34.0.0). Not linked into the app. | https://developer.android.com/studio/terms |
| Android Emulator | not pinned | Android SDK License Agreement | Downloaded at run time by sdkmanager (emulator). Not linked into the app. The app sets no channel, so sdkmanager uses the stable channel. | https://dl.google.com/android/repository/repository2-1.xml |
| Android SDK Platform-Tools | not pinned | Android SDK License Agreement | Downloaded at run time by sdkmanager (platform-tools). Not linked into the app. The app sets no channel, so sdkmanager uses the stable channel. | https://dl.google.com/android/repository/repository2-1.xml |
| Android system image (Google APIs, arm64-v8a) | android-34 | Android SDK License Agreement | Downloaded at run time by sdkmanager (system-images;android-34;google_apis;arm64-v8a). Not linked into the app. Not checked against the license list in repository2-1.xml. | https://dl.google.com/android/repository/sys-img/google_apis/sys-img2-1.xml |
| qampanion-skill | v1.0.0 | MIT | Downloaded at run time. Not linked into the app. Own project of the authors, licensed MIT by their decision. | https://github.com/qampanion/qampanion-skill |
| qampanion-demo | v1.0.0 | MIT | Downloaded at run time. Not linked into the app. Own project of the authors, licensed MIT by their decision. | https://github.com/qampanion/qampanion-demo |
