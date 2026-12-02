# Conditional Compilation Guide

## Preface

The One Login codebase employs conditional compilation to facilitate the development of the app when targetting the simulator, running tests and to control the deployment of features.

> **_Note:_**: As of today, the delivery process supports a single release train. That is to say, once code becomes part of the codebase, it is on its way to production. Using conditional compilation allows us to control the features that are expected to reach production [^1] without blocking development of these features. When conditional compilation is used alongside build configuration[^1], a feature can also be delivered exclusively to a specific environment either for testing or for delivery to a limited group like "friends and family" for prooving.

Conditional compilation is meant to be used sparingly, targetted, purposefully and in limited scope. While it can be a useful tool to free development and control deployment of features, when used carelessly it increases both complexity and risks to the codebase.

It expects a developer working with the codebase **to know** how conditional compilation is used and where, else code may _seemingly_ behave unexpectedly.

While complexity and risk cannot be completely eliminated, using the following best practices does reduce them considerably.

## Usage

An "Active Compilation Condition"[^2], from this point forward, known as "conditional", should be defined in a build configuration. A conditional is **defined as a string literal, not a boolean**. In other words, a conditional does not have true/false values. It is merely **the presence** of a conditional in the build configuration that **enables conditional compilation** in the codebase.

The One Login codebase defines the following conditionals to control what code conditionaly compiles in the codebase.

* `DEBUG` - Defined and used in the `debug` configuration. This is a broad conditional that is meant a a "catch-all" condition to ease development. Examples of code that is conditionally compiled during development are:   
* * A developer menu that can be used for debugging.   
* * Use a different application delegate when running tests that eliminates side effects and aims to speed up tests by not performing the normal application launch.   
* * Use a debug provider for Firebase which "is designed to enable testing applications on a simulator or test environment.", [AppCheckDebugProvider](https://firebase.google.com/docs/reference/swift/firebaseappcheck/api/reference/Classes/AppCheckDebugProvider)

* `SHARING_ENABLED` - Defined and used, on-demand, at any build configuration. This conditional controls the release of the [Wallet Sharing](wallet-sharing-guide.md) feature. 

## Guidelines

A conditional should be used in a way that does not incur:

* Any side effects.
* A performance overhead.
* Defects.

for any code outside the conditional.

### By default, code should **always** do what is expected of the app.

It should be clear to a developer reading what the **production** code is.

```swift

public func isFaceID(type: LABiometryType) -> Bool {
	#if targetEnvironment(simulator)
		return true
	#else 
		return type.isFaceID()
	#endif
}
```

By default, the code uses the passed `LABiometryType` instance to evaluate whether or not the device supports Face ID. During development, when targetting the Simulator, the code always returns `true`.

### Conditional compilation should be opt-in

The codebase must not rely on code behind a conditional to work as expected.

```swift

public func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
	#if DISABLE_SSL_PINNING
		return (.performDefaultHandling, nil)
	#endif


	// The code is expected to do SSL PINNING
}
```

By default, the code performs a server trust evaluation by confirming that the key of the public certificate matches the known key to the app. The code uses the `DISABLE_SSL_PINNING` conditional in case the public key for an environment is not available to the app for the build configuration.

As opposed to:

```swift

public func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
	#if ENABLE_SSL_PINNING
	// The code is expected to do SSL PINNING
	#endif


	return (.performDefaultHandling, nil)
}
```

In this case, server trust evaluation **requires** the `ENABLE_SSL_PINNING` conditional to be defined.

### A conditional should operate at the root of a feature/functionality

A developer should be able to, at a glance, tell how the codebase is wired and what codepath will be run.

```swift
#if IS_RUNNING_TESTS
UIApplicationMain(
    CommandLine.argc,
    CommandLine.unsafeArgv,
    nil,
    NSStringFromClass(TestAppDelegate.self)
)
#else
UIApplicationMain(
    CommandLine.argc,
    CommandLine.unsafeArgv,
    nil,
    NSStringFromClass(AppDelegate.self)
)
#endif
```

In this case, when the `IS_RUNNING_TESTS` conditional is defined, the app uses the `TestAppDelegate` as its application delegate instead of the `AppDelegate`. Effectively, any code that stems from the `AppDelegate` is effectively pruned.

### A conditional should operate at the highest level of abstraction possible

The conditional should not interweave with the code paths that make up a feature. It should also operate at a high level of abstraction of an implementation.


```swift
struct Report: Decodable {
    let title: String
    let isArchive: Bool
}

extension Array where Element == Report {

    static func load(from url: URL) throws -> [Report] {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([Report].self, from: data)
    }
}
```

The conditional operates at the level of returning the reports with a boolean to indicate whether or not they are available.

```swift
func reports(from url: URL) -> (available: Bool, reports: [Report]) {
    #if REPORTS_ENABLED
    let reports = try [Report].load(from: url)
    return (true, reports.filter { !$0.isArchive })
    #else
    return (false, [])
    #endif
}
```

As opposed to:

```swift
func reports(fileURL: URL, includeArchive: Bool) throws -> (available: Bool, reports: [Report]) {
    #if REPORTS_ENABLED
    let available = true
    #else
    let available = false
    #endif

    let reports = try [Report].load(from: fileURL)

    #if REPORTS_ENABLED
    return (available, reports.filter { !$0.isArchive })
    #else
    return (available, [])
    #endif
}
```

Which uses the conditional to decide if the reports are available, loads the reports irrespectively and can potentially throw an error.

### A conditional should neither be tied to a partial implementation nor its details

Coupling the conditional to a partial implementation of a code structure makes the code harder to read, is error prone by being open to modification and adds a maintanance overhead every time the underlying implementation changes.

```swift
#if BAR
struct Bar {
    public let hasValues: Bool
    public let values: [String]
}

extension Consumer {
    func consume(bar: Bar) {
        let hasValues = bar.hasValues
        let values = bar.values
    }
}
#endif

final class Consumer {
    
    func consume() {
        let hasValues = false
        let values = [String]()
    }
}
```

As opposed to:

```swift
struct Bar {
    public var hasValues: Bool {
        #if BAR
            return true
        #else
          return false
        #endif
    }
    public var values: [String] {
        #if BAR
            return ["foo", "bar", "foobar"]
        #else
          return []
        #endif
    }
}

final class Consumer {
    func consume(bar: Bar) {
        let hasValues = bar.hasValues
        let values = bar.values
    }
}
```

### Prefer a factory method alongside a conditional

A developer should be able to, at a glance, tell how what instance/object graph/dependency is used by the codebase.

```swift
static func make() -> FooProtocol
#if MOCKS
	return MockFoo(bar: MockBar())
#else
	return Foo()
#endif
```

By using a factory method, code can decide what implementation to return based on the conditional. That keeps the decision centralised, ensuring the codebase works with the mock without having to maintaing the conditional.


## Future work

The CI/CD should both own/manage the build configuration and by extension the use of conditionals. By operating like a master override, our CI/CD effectively that provides strong guarantees on how what code is delivered.


## Further Reading
* [Conditional Compilation, Part 1: Precise Feature Flags](https://davedelong.com/blog/2018/07/25/conditional-compilation-in-swift-part-1/) - Dave DeLong, iOS/macOS engineer working at Apple


[^1]: The One Login app uses a number of build configurations, each typically used to target a different environment (e.g. the `build` configuration builds the app for the `build` environment, the `staging` configuration for the `staging` environment, so does `integration` and `release`).
[^2]: Conditionals make use of [Active Compilation Conditions](https://developer.apple.com/documentation/xcode/build-settings-reference#Active-Compilation-Conditions) (i.e.  `SWIFT_ACTIVE_COMPILATION_CONDITIONS` build setting) that are supported natively by the Swift compiler.