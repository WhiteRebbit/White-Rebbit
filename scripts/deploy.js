const { ethers } = require("hardhat");

async function main() {
  // ЗАМІНИ на свої адреси
  const initialOwner  = "0x18728bC4bBf5D4776c06cD489865A8E54FA9fa30";
  const techWallet    = "0x81fC9EFfFDaA7f201381f483f180bD180C5fA3da";
  const lotteryWallet = "0xC4f98deB628E5249d4FE53e0FdE21EB4cC6513F4";


  // Кількість токенів (штук, контракт помножить на 10^18)
  const initialSupply = "1000000000";

  const Factory = await ethers.getContractFactory("WhiteRebbit");
  const c = await Factory.deploy(initialOwner, techWallet, lotteryWallet, initialSupply);
  await c.waitForDeployment();

  console.log("✅ WhiteRebbit deployed at:", await c.getAddress());
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
