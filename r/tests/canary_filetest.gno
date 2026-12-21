// PKGPATH: gno.land/r/test/canary
package canary

var current bool

var pkgPath string

var isCode bool

var isUser bool

var isUserCall bool

var isUserRun bool

var isEphemeral bool

var previousNil bool

func init(cur realm) {
	current = cur.IsCurrent()
	pkgPath = cur.PkgPath()
	isCode = cur.IsCode()
	isUser = cur.IsUser()
	isUserCall = cur.IsUserCall()
	isUserRun = cur.IsUserRun()
	isEphemeral = cur.IsEphemeral()
	previousNil = cur.Previous() == nil
}

func main() {
	println(current)
	println(pkgPath)
	println(isCode)
	println(isUser)
	println(isUserCall)
	println(isUserRun)
	println(isEphemeral)
	println(previousNil)
}

// Output:
// true
// gno.land/r/test/canary
// true
// false
// false
// false
// false
// false
