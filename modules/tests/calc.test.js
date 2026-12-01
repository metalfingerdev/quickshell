// Run: node modules/tests/calc.test.js
const assert = require("assert")
const { load, test } = require("./harness")
const C = load("services/Calc.js")
const v = t => C.evaluate(t)?.value ?? null

test("sums anywhere", () => { assert.strictEqual(v("6*7"), "42"); assert.strictEqual(v("2 + 2"), "4"); assert.strictEqual(v("10 / 4"), "2.5") })
test("a comma is a decimal point in a plain sum", () => assert.strictEqual(v("1,5+1"), "2.5"))
test("a power, and a percentage", () => { assert.strictEqual(v("2^10"), "1024"); assert.strictEqual(v("10 % 3"), "1") })
test("words and bare numbers are not sums", () => { assert.strictEqual(v("firefox"), null); assert.strictEqual(v("42"), null); assert.strictEqual(v("2 apps"), null) })
test("= is the calculator alone, with names", () => {
    assert.strictEqual(v("=sqrt(16)"), "4"); assert.strictEqual(v("= pi"), "3.1415926536"); assert.strictEqual(v("=pow(2,8)"), "256")
    assert.strictEqual(v("=1e3 + 1"), "1001")
})
test("nothing but the names runs", () => {
    for (const t of ["=constructor", "=toString", "=valueOf", "=hasOwnProperty", "=sqrt.constructor", "=pi.constructor",
                     "=Math", "=this", "=process", "=eval(1)", "=sqrt(16).constructor", "=1;2", "=a=1", "=[1]", "=`1`", "=\"x\"",
                     "=(function(){})()", "=2e.constructor", "=__proto__"])
        assert.strictEqual(C.evaluate(t), null, t)
})
test("an error, an infinity or not a number is no answer", () => {
    for (const t of ["=1/0", "=sqrt(-1)", "=(1+", "=)(", "=log(0)"]) assert.strictEqual(C.evaluate(t), null, t)
})
