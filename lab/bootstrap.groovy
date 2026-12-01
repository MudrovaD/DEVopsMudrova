import jenkins.model.Jenkins
import hudson.model.*
import hudson.slaves.*
import hudson.security.*
import hudson.plugins.git.GitSCM
import org.jenkinsci.plugins.workflow.job.WorkflowJob
import org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition
import com.cloudbees.plugins.credentials.*
import com.cloudbees.plugins.credentials.domains.Domain
import com.cloudbees.jenkins.plugins.sshcredentials.impl.BasicSSHUserPrivateKey

def j = Jenkins.get()
def dir = new File(System.getenv('LAB_DIR'))
def realm = new HudsonPrivateSecurityRealm(false)
realm.createAccount('student', new File(dir,'password').text.trim())
j.securityRealm = realm
def auth = new FullControlOnceLoggedInAuthorizationStrategy()
auth.allowAnonymousRead = false
j.authorizationStrategy = auth
j.numExecutors = 0
def node = new DumbSlave('agent-linux', new File(dir,'agent').path, new JNLPLauncher(true))
node.labelString = 'linux-python'
node.numExecutors = 1
node.mode = Node.Mode.EXCLUSIVE
j.addNode(node)
def key = new BasicSSHUserPrivateKey.DirectEntryPrivateKeySource(new File(dir,'clientkey').text)
SystemCredentialsProvider.getInstance().getStore().addCredentials(Domain.global(),
    new BasicSSHUserPrivateKey(CredentialsScope.GLOBAL,'deploy-ssh',System.getProperty('user.name'),key,'','LifeDays deploy server'))
def job = j.createProject(WorkflowJob,'LifeDays')
def scm = new GitSCM(System.getenv('LAB_SCM'))
scm.branches[0].name = '*/main'
job.definition = new CpsScmFlowDefinition(scm,'Jenkinsfile')
job.save()
j.save()
new File(dir,'agent.secret').text = node.toComputer().jnlpMac
