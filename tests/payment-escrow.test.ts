import { describe, it, expect, beforeEach } from "vitest";

interface PaymentEscrowState {
  admin: string;
  paused: boolean;
  escrowTotal: bigint;
  escrows: Map<string, { sponsor: string; totalAmount: bigint; remainingAmount: bigint; participantCount: bigint }>;
  payments: Map<string, { amount: bigint; paidAt: bigint }>;
}

const mockContract: PaymentEscrowState = {
  admin: "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM",
  paused: false,
  escrowTotal: 0n,
  escrows: new Map(),
  payments: new Map(),
};

const isAdmin = (caller: string) => caller === mockContract.admin;

const mockPaymentEscrow = {
  fundEscrow(caller: string, trialId: string, amount: bigint) {
    if (mockContract.paused) return { error: 405 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 401 };
    if (amount <= 0n) return { error: 407 };
    const escrow = mockContract.escrows.get(trialId);
    if (escrow) {
      mockContract.escrows.set(trialId, {
        ...escrow,
        totalAmount: escrow.totalAmount + amount,
        remainingAmount: escrow.remainingAmount + amount,
      });
    } else {
      mockContract.escrows.set(trialId, {
        sponsor: caller,
        totalAmount: amount,
        remainingAmount: amount,
        participantCount: 0n,
      });
    }
    mockContract.escrowTotal += amount;
    return { value: true };
  },

  releasePayment(caller: string, trialId: string, participant: string, milestoneId: bigint, amount: bigint) {
    if (mockContract.paused) return { error: 405 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 401 };
    if (amount <= 0n) return { error: 407 };
    const escrow = mockContract.escrows.get(trialId);
    if (!escrow) return { error: 403 };
    if (caller !== escrow.sponsor) return { error: 400 };
    if (escrow.remainingAmount < amount) return { error: 402 };
    const key = `${trialId}-${participant}-${milestoneId}`;
    if (mockContract.payments.has(key)) return { error: 406 };
    mockContract.payments.set(key, { amount, paidAt: 100n });
    mockContract.escrows.set(trialId, { ...escrow, remainingAmount: escrow.remainingAmount - amount });
    return { value: true };
  },

  refundEscrow(caller: string, trialId: string) {
    if (mockContract.paused) return { error: 405 };
    if (trialId === "0x0000000000000000000000000000000000000000000000000000000000000000") return { error: 401 };
    const escrow = mockContract.escrows.get(trialId);
    if (!escrow) return { error: 403 };
    if (caller !== escrow.sponsor) return { error: 400 };
    if (escrow.remainingAmount <= 0n) return { error: 402 };
    mockContract.escrowTotal -= escrow.remainingAmount;
    mockContract.escrows.set(trialId, { ...escrow, remainingAmount: 0n });
    return { value: true };
  },

  getEscrow(trialId: string) {
    const escrow = mockContract.escrows.get(trialId);
    return escrow ? { value: escrow } : { error: 403 };
  },
};

describe("PaymentEscrow Contract", () => {
  beforeEach(() => {
    mockContract.admin = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM";
    mockContract.paused = false;
    mockContract.escrowTotal = 0n;
    mockContract.escrows = new Map();
    mockContract.payments = new Map();
  });

  it("should fund escrow", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockPaymentEscrow.fundEscrow("ST2CY5...", trialId, 1000n);
    expect(result).toEqual({ value: true });
    expect(mockContract.escrows.get(trialId)).toEqual({
      sponsor: "ST2CY5...",
      totalAmount: 1000n,
      remainingAmount: 1000n,
      participantCount: 0n,
    });
    expect(mockContract.escrowTotal).toBe(1000n);
  });

  it("should release payment", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockPaymentEscrow.fundEscrow("ST2CY5...", trialId, 1000n);
    const result = mockPaymentEscrow.releasePayment("ST2CY5...", trialId, "ST3NB...", 1n, 500n);
    expect(result).toEqual({ value: true });
    expect(mockContract.payments.get(`${trialId}-ST3NB...-1`)).toEqual({ amount: 500n, paidAt: 100n });
    expect(mockContract.escrows.get(trialId)!.remainingAmount).toBe(500n);
  });

  it("should refund escrow", () => {
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    mockPaymentEscrow.fundEscrow("ST2CY5...", trialId, 1000n);
    const result = mockPaymentEscrow.refundEscrow("ST2CY5...", trialId);
    expect(result).toEqual({ value: true });
    expect(mockContract.escrows.get(trialId)!.remainingAmount).toBe(0n);
    expect(mockContract.escrowTotal).toBe(0n);
  });

  it("should prevent payment when paused", () => {
    mockContract.paused = true;
    const trialId = "0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef";
    const result = mockPaymentEscrow.fundEscrow("ST2CY5...", trialId, 1000n);
    expect(result).toEqual({ error: 405 });
  });
});