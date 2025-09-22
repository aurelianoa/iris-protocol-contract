import { ethers } from "hardhat";

async function main() {
    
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
    const emitter2 = await EmitterTest.deploy();
    await emitter2.deployed();
    console.log(`EmitterTest2 deployed to ${emitter2.address}`);


    const ListenerTest = await ethers.getContractFactory("ListenerTest");
    const listener = await ListenerTest.deploy();
    await listener.deployed();
    console.log(`ListenerTest deployed to ${listener.address}`);
    const listener2 = await ListenerTest.deploy();
    await listener2.deployed();
    console.log(`ListenerTest2 deployed to ${listener2.address}`);
    const listener3 = await ListenerTest.deploy();
    await listener3.deployed();
    console.log(`ListenerTest3 deployed to ${listener3.address}`);
    const listener4 = await ListenerTest.deploy();
    await listener4.deployed();
    console.log(`ListenerTest4 deployed to ${listener4.address}`);

    /// registering the gateway
    await iris.setAuthorizedOperator(gateway.address, true);
    await gateway.registerNetwork(iris.address, true, "v1.0.0");
    
    await gateway.createPlan("test", ethers.utils.parseEther("0"), 1);
    await gateway.createPlan("individual", ethers.utils.parseEther("0.08"), 1);
    await gateway.createPlan("basic", ethers.utils.parseEther("0.1"), 3);
    await gateway.createPlan("premium", ethers.utils.parseEther("0.15"), 6);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});