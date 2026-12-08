pipeline{
    agent any
    options {
        // Enables ANSI color rendering across the entire pipeline
        ansiColor('xterm')
    }
    parameters{
        string(name: 'VERSION', defaultValue: '', description: 'Dynamically passed from upstream job' )
    }
    stages{
        stage('Deploy'){
            steps{
                echo 'Deploying...'
                echo "version from params: ${params.VERSION}"
            }
        }
    }
    post {
        always {
            echo 'Cleaning up workspace...'
            cleanWs()
        }
    }
}
    