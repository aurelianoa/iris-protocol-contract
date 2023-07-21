import { ethers } from "hardhat";

async function main() {
    

    const ListenerTest = await ethers.getContractFactory("ListenerTest");
    const listener = await ListenerTest.attach("0xd39de577BeF225dD97D28C98E5EA91c139a5A60B");

    /// funding the contract with 0.1 ETH

    
    await listener.fund({value: ethers.utils.parseEther("0.2")});
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});