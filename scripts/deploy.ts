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
    /*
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
    await gateway.registerNetwork(iris.address, true, "v1.0.0");
    */
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
