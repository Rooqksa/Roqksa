export const multipliers = [40, 5, 15, 5, 25, 5, 10, 7];
export const cabinWeights = [2, 22, 8, 22, 5, 22, 12, 17];

export function drawSpaceWheel(stakes, reserve, random = randomBelow) {
  const pot = stakes.reduce((total, amount) => total + amount, 0n);
  const available = reserve > 0n ? reserve : 0n;
  const limit = (85n * pot + 10n * available) / 100n;
  const payouts = stakes.map((amount, index) => amount * BigInt(multipliers[index]));
  const eligible = payouts.flatMap((payout, index) => payout <= limit ? [index] : []);
  let winner;
  if (!eligible.length) {
    winner = payouts.reduce((best, payout, index) => payout < payouts[best] ? index : best, 0);
  } else {
    const weight = eligible.reduce((total, index) => total + cabinWeights[index], 0);
    let ticket = random(weight);
    winner = eligible.find(index => {
      ticket -= cabinWeights[index];
      return ticket < 0;
    });
  }
  return { winner, reserve: reserve + pot - payouts[winner] };
}

function randomBelow(bound) {
  const sample = new Uint8Array(1);
  const cutoff = 256 - 256 % bound;
  do {
    crypto.getRandomValues(sample);
  } while (sample[0] >= cutoff);
  return sample[0] % bound;
}
