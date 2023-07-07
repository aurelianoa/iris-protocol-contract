import { ethers } from "hardhat";
import { Signer } from "ethers";

async function main() {
    let owner: Signer;
    [owner] = await ethers.getSigners();
    const ownerAddress = await owner.getAddress();

    const Iris = await ethers.getContractFactory("Iris");
    const Gateway = await ethers.getContractFactory("Gateway");

    const iris = await Iris.deploy();
    await iris.deployed();
    console.log(`Iris deployed to ${iris.address}`);

    const gateway = await Gateway.deploy();
    await gateway.deployed();
    console.log(`Gateway deployed to ${gateway.address}`);

    /// deploy emmiter and listener contracts
    const EmitterTest = await ethers.getContractFactory("EmitterTest");
    const emitter = await EmitterTest.deploy();
    await emitter.deployed();
    console.log(`EmitterTest deployed to ${emitter.address}`);
    const ListenerTest = await ethers.getContractFactory("ListenerTest");
    const listener = await ListenerTest.deploy();
    await listener.deployed();
    console.log(`ListenerTest deployed to ${listener.address}`);
    /// registering the gateway
    await iris.setAuthorizedOperator(gateway.address, true);
    await gateway.registerNetwork(iris.address, true, "1.0");
    
    await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), 3);
    await gateway.connect(owner).createPlan("individual", ethers.utils.parseEther("0.08"), 1);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});