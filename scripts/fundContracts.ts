import { ethers } from "hardhat";

async function main() {
    

    const ListenerTest = await ethers.getContractFactory("ListenerTest");
    const listener = await ListenerTest.attach("0x97968dCac1B4382C99c9D62C5512C2812C40bD0b");

    /// funding the contract with 0.1 ETH

    
    await listener.fund({value: ethers.utils.parseEther("0.2")});
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});