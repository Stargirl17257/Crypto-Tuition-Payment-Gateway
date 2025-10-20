
import { describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;

/*
  Basic tests for the Crypto Tuition Payment Gateway with Grading System.
  This smart contract integrates payment processing with academic grading management.
*/

describe("Crypto Tuition Payment Gateway with Grading System", () => {
  it("ensures simnet is well initialised", () => {
    expect(simnet.blockHeight).toBeDefined();
  });

  it("should verify contract deployment", () => {
    const { result } = simnet.callReadOnlyFn("crypto-tuition-gateway", "get-contract-owner", [], address1);
    expect(result).toBeDefined();
  });

  it("should test basic contract functions", () => {
    // Test contract owner function
    const { result: owner } = simnet.callReadOnlyFn("crypto-tuition-gateway", "get-contract-owner", [], address1);
    expect(owner).toBeDefined();
    
    // Test total students counter
    const { result: students } = simnet.callReadOnlyFn("crypto-tuition-gateway", "get-total-students", [], address1);
    expect(students).toBeUint(0);
  });

  it("should test contract balance", () => {
    const { result } = simnet.callReadOnlyFn("crypto-tuition-gateway", "get-contract-balance", [], address1);
    expect(result).toBeDefined();
  });

  it("should get system status", () => {
    const { result: semester } = simnet.callReadOnlyFn("crypto-tuition-gateway", "get-current-semester", [], address1);
    expect(semester).toBeUint(1);
    
    const { result: paused } = simnet.callReadOnlyFn("crypto-tuition-gateway", "is-contract-paused", [], address1);
    expect(paused).toBeBool(false);
  });
});
