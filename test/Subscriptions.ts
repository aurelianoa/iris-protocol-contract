import { expect } from "chai";
import { ethers } from "hardhat";
import { Signer } from "ethers";
import {Iris, Gateway, EmitterTest, ListenerTest, ListenerFailTest} from "../typechain-types";

describe.only("Iris with subscriptions Test", function () {
    let owner: Signer;
    let addr: Signer;
    let receiver: Signer;
    let iris: Iris;
    let gateway: Gateway;
    let emitter: EmitterTest;
    let listener: ListenerTest;
    let listener2: ListenerTest;
    let listener3: ListenerTest;
    let listener4: ListenerFailTest;

    beforeEach(async function () {
        [owner, receiver, addr] = await ethers.getSigners();

        const irisFactory = await ethers.getContractFactory("Iris");
        iris = await irisFactory.connect(owner).deploy();
        await iris.deployed();

        const emitterTestFactory = await ethers.getContractFactory("EmitterTest");
        emitter = await emitterTestFactory.connect(addr).deploy();
        await emitter.deployed();

        const listenerTestFactory = await ethers.getContractFactory("ListenerTest");
        listener = await listenerTestFactory.connect(addr).deploy();
        await listener.deployed();

        listener2 = await listenerTestFactory.connect(owner).deploy();
        await listener2.deployed();

        listener3 = await listenerTestFactory.connect(owner).deploy();
        await listener3.deployed();
        
        const ownerAddress = await owner.getAddress();
        await iris.connect(owner).setAuthorizedAdmin(ownerAddress, true);

        const paymentgatewayFactory = await ethers.getContractFactory("Gateway");
        gateway = await paymentgatewayFactory.connect(owner).deploy();
        await iris.connect(owner).setAuthorizedOperator(gateway.address, true);

        //await iris.connect(operator).setChannel(emitter.address, [listener.address, listener2.address]);
    });
    describe("Plans, Subscriptions and usage", function () {
        /// test if a use can susbscribe  for 0.1 ETH
        it("Should subscribe for 0.1 ETH", async function () {  
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), iris.address, 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
        });

        it("Should subscribe for 0.1 ETH and create a channel", async function () {
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), iris.address, 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            const tx = await gateway.connect(addr).createChannel("basic", emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted; 
        });

        it("Should Subscribe, create a channel and use it", async function(){
            /// owner of Gateway contract creates a plan
            await gateway.connect(owner).createPlan("basic", ethers.utils.parseEther("0.1"), iris.address, 3);
            /// addr subscribes to the plan
            await gateway.connect(addr).subscribe("basic", { value: ethers.utils.parseEther("0.1") });
            const tx = await gateway.connect(addr).createChannel("basic", emitter.address, [listener.address, listener2.address]);
            expect(tx).not.be.reverted;
            
            const tx2 = await gateway.connect(addr).setChannelStatus("basic", emitter.address, true);
            expect(tx2).not.be.reverted;

            await emitter.testBroadcastWithData(iris.address, "testIrisEvent");

            expect(await listener.getLastMessageWithData(emitter.address)).to.equal(true);
            expect(await listener2.getLastMessageWithData(emitter.address)).to.equal(true);
        });

    });
});